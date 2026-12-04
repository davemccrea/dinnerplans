defmodule DinnerPlans.Kitchen.ShoppingList do
  @moduledoc """
  The week's dinners' ingredients merged by ingredient and, if asked, the staples not
  already among them, grouped by the Bring! list (shop) they go to, pantry ones last. An ingredient
  without a store goes to the default list; a nil store means no lists are synced.
  """
  use Ash.Resource.Actions.Implementation

  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.IngredientLine

  @impl true
  def run(input, _opts, context) do
    %{monday: monday, skip_planned: skip_planned, include_staples: include_staples} =
      input.arguments

    opts = Ash.Context.to_opts(context)
    default = Kitchen.default_bring_list!(opts)

    dinners =
      monday
      |> Kitchen.list_week!(
        [load: [meal: [meal_ingredients: [ingredient: [:name, :store_list]]]]] ++ opts
      )
      |> Enum.filter(&(&1.meal && &1.id not in skip_planned))
      |> Enum.flat_map(& &1.meal.meal_ingredients)
      |> Enum.reject(&is_nil(&1.ingredient))
      |> Enum.group_by(& &1.ingredient.id)
      |> Enum.map(fn {_id, [first | _] = rows} ->
        # "1 tbsp" sugar is no use in a shop, so only buyable details go along.
        details =
          rows
          |> Enum.map(& &1.details)
          |> Enum.reject(&(is_nil(&1) or IngredientLine.spoonful?(&1)))

        %{
          ingredient: first.ingredient,
          details: if(details != [], do: Enum.join(details, " + ")),
          staple?: false,
          pantry?: first.ingredient.pantry
        }
      end)

    in_dinners = MapSet.new(dinners, & &1.ingredient.id)

    staples =
      if include_staples do
        for staple <- Kitchen.list_staples!([load: [:name, :store_list]] ++ opts),
            staple.id not in in_dinners,
            do: %{ingredient: staple, details: nil, staple?: true, pantry?: false}
      else
        []
      end

    (dinners ++ staples)
    # Pantry items last in their shop: likely at home, there to check.
    |> Enum.sort_by(&{&1.pantry?, String.downcase(&1.ingredient.name)})
    # By uuid: the same list loaded through different ingredients needn't compare equal.
    |> Enum.group_by(&store_uuid(&1.ingredient.store_list || default))
    |> Enum.map(fn {_uuid, [first | _] = items} ->
      %{store: first.ingredient.store_list || default, items: items}
    end)
    |> Enum.sort_by(&((&1.store && &1.store.name) || ""))
    |> then(&{:ok, &1})
  end

  defp store_uuid(nil), do: nil
  defp store_uuid(store), do: store.uuid
end
