defmodule Easymeals.Kitchen.SendToBring do
  @moduledoc "Puts each item of the week's shopping list on its store's Bring! list. Stops at the first list that fails."
  use Ash.Resource.Actions.Implementation

  alias Easymeals.Bring.Client
  alias Easymeals.Kitchen

  @impl true
  def run(input, _opts, _context) do
    input.arguments.monday
    |> Kitchen.shopping_list!()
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
