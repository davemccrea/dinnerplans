defmodule Easymeals.Kitchen.SendToBring do
  @moduledoc "Puts each item of the week's shopping list on its store's Bring! list. Stops at the first list that fails."
  use Ash.Resource.Actions.Implementation

  alias Easymeals.Bring.Client
  alias Easymeals.Kitchen

  @impl true
  def run(input, _opts, _context) do
    skip = input.arguments.skip_ingredients

    input.arguments.monday
    |> Kitchen.shopping_list!(input.arguments.skip_dates)
    |> Enum.map(fn group ->
      %{group | items: Enum.reject(group.items, &(&1.ingredient.id in skip))}
    end)
    |> save_groups()
  end

  @doc "Saves `[%{store: _, items: [%{ingredient: _, amount: _}]}]` to Bring!, skipping empty groups."
  def save_groups(groups) do
    groups
    |> Enum.reject(&(&1.items == []))
    |> Enum.reduce_while(:ok, fn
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
end
