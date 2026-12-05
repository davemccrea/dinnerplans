defmodule DinnerPlans.Kitchen.FoldCustoms do
  @moduledoc """
  A custom ingredient named like a catalog item (typed or seeded before the catalog was
  synced) would never change language: its rows point at the catalog item instead, and it
  goes. The catalog item takes the custom one's list rules and store only if it has none of
  them. Names match as everywhere else, by `Vocabulary.catalog_key/2`.
  """
  use Ash.Resource.Actions.Implementation

  require Ash.Query
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.Ingredient
  alias DinnerPlans.Kitchen.MealIngredient
  alias DinnerPlans.Kitchen.Vocabulary

  @impl true
  def run(_input, _opts, context) do
    opts = Ash.Context.to_opts(context)
    vocabulary = Kitchen.ingredient_vocabulary!(opts)
    ingredients = Kitchen.list_ingredients!(opts)
    by_key = Map.new(for %{key: key} = i <- ingredients, key != nil, do: {key, i})

    folds =
      for %{key: nil} = custom <- ingredients,
          key = Vocabulary.catalog_key(vocabulary, custom.custom_name),
          do: {custom, by_key[key]}

    for {custom, catalog} <- folds do
      MealIngredient
      |> Ash.Query.filter(ingredient_id == ^custom.id)
      |> Ash.bulk_update!(:point_at_ingredient, %{ingredient_id: catalog.id}, opts)
    end

    for {_id, [{_, catalog} | _] = pairs} <- Enum.group_by(folds, fn {_, k} -> k.id end),
        !catalog.always_add and !catalog.leave_off and is_nil(catalog.store_list_id) do
      rules =
        pairs
        |> Enum.map(&elem(&1, 0))
        |> Enum.min_by(&{!&1.always_add, !&1.leave_off, is_nil(&1.store_list_id)})
        |> Map.take([:always_add, :leave_off, :store_list_id])

      Ash.update!(catalog, rules, [action: :take_list_rules] ++ opts)
    end

    if folds != [] do
      ids = for {custom, _} <- folds, do: custom.id
      Ingredient |> Ash.Query.filter(id in ^ids) |> Ash.bulk_destroy!(:destroy, %{}, opts)
    end

    :ok
  end
end
