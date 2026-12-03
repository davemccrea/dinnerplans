defmodule Easymeals.Kitchen.ShoppingList do
  @moduledoc """
  The week's ingredients merged by ingredient and grouped by the Bring! list (shop)
  they go to. An ingredient without a store goes to the default list; a nil store
  means no lists are synced.
  """
  use Ash.Resource.Actions.Implementation

  alias Easymeals.Kitchen

  @impl true
  def run(input, _opts, _context) do
    default = Kitchen.default_bring_list!()

    input.arguments.monday
    |> Kitchen.list_week!(load: [meal: [meal_ingredients: [ingredient: [:name, :store_list]]]])
    |> Enum.filter(&(&1.meal && &1.date not in input.arguments.skip_dates))
    |> Enum.flat_map(& &1.meal.meal_ingredients)
    |> Enum.group_by(& &1.ingredient.id)
    |> Enum.map(fn {_id, [first | _] = rows} ->
      amounts = rows |> Enum.map(& &1.amount) |> Enum.reject(&is_nil/1)
      %{ingredient: first.ingredient, amount: if(amounts != [], do: Enum.join(amounts, " + "))}
    end)
    |> Enum.sort_by(&String.downcase(&1.ingredient.name))
    |> Enum.group_by(&(&1.ingredient.store_list || default))
    |> Enum.map(fn {store, items} -> %{store: store, items: items} end)
    |> Enum.sort_by(&((&1.store && &1.store.name) || ""))
    |> then(&{:ok, &1})
  end
end
