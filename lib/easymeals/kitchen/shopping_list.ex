defmodule Easymeals.Kitchen.ShoppingList do
  @moduledoc """
  The week's ingredients merged by ingredient and grouped by the Bring! list
  (shop) they go to, and sending them there.
  """

  alias Easymeals.Bring.Client
  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.{BringList, Ingredient}

  @doc """
  `[%{store: %BringList{} | nil, items: [%{ingredient: _, amount: "1 + 2" | nil}]}]`.
  An ingredient without a store goes to the default list; nil store means no lists are synced.
  """
  def for_week(monday) do
    default = Ash.read_one!(BringList, action: :default)

    Kitchen.list_week!(monday, load: [meal: [meal_ingredients: [ingredient: :store_list]]])
    |> Enum.filter(& &1.meal)
    |> Enum.flat_map(& &1.meal.meal_ingredients)
    |> Enum.group_by(& &1.ingredient.id)
    |> Enum.map(fn {_id, [first | _] = rows} ->
      amounts = rows |> Enum.map(& &1.amount) |> Enum.reject(&is_nil/1)
      %{ingredient: first.ingredient, amount: if(amounts != [], do: Enum.join(amounts, " + "))}
    end)
    |> Enum.sort_by(&String.downcase(Ingredient.name(&1.ingredient)))
    |> Enum.group_by(&(&1.ingredient.store_list || default))
    |> Enum.map(fn {store, items} -> %{store: store, items: items} end)
    |> Enum.sort_by(&((&1.store && &1.store.name) || ""))
  end

  @doc "Puts every item on its store's list. Stops at the first list that fails."
  def send_to_bring(groups) do
    Enum.reduce_while(groups, :ok, fn
      %{store: nil}, _ ->
        {:halt, {:error, "no Bring! lists yet; sync them in Settings"}}

      %{store: store, items: items}, _ ->
        items =
          Enum.map(items, fn item ->
            %{
              name: item.ingredient.key || item.ingredient.custom_name,
              specification: item.amount
            }
          end)

        case Client.save_items(store.uuid, items) do
          :ok -> {:cont, :ok}
          {:error, reason} -> {:halt, {:error, "#{store.name}: #{reason}"}}
        end
    end)
  end

  @doc "The list as plain text, to paste into Bring! by hand."
  def as_text(groups) do
    Enum.map_join(groups, "\n\n", fn group ->
      lines =
        Enum.map(group.items, fn item ->
          Enum.join(
            [Ingredient.name(item.ingredient), item.amount] |> Enum.reject(&is_nil/1),
            " – "
          )
        end)

      Enum.join([(group.store && group.store.name) || "?" | lines], "\n")
    end)
  end
end
