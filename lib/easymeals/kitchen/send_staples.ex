defmodule Easymeals.Kitchen.SendStaples do
  @moduledoc """
  Puts every staple on its store's Bring! list, the default list if it has none.
  A staple already on the list is left alone, so its amount (from the week's meals,
  or typed in Bring!) isn't wiped.
  """
  use Ash.Resource.Actions.Implementation

  alias Easymeals.Bring.Client
  alias Easymeals.Kitchen

  @impl true
  def run(_input, _opts, _context) do
    default = Kitchen.default_bring_list!()

    groups =
      Kitchen.list_staples!(load: :store_list)
      |> Enum.group_by(&(&1.store_list || default), &%{ingredient: &1, amount: nil})
      |> Enum.map(fn {store, items} -> %{store: store, items: items} end)

    with {:ok, groups} <- drop_listed(groups), do: Kitchen.SendToBring.save_groups(groups)
  end

  defp drop_listed(groups) do
    Enum.reduce_while(groups, {:ok, []}, fn
      # No lists synced; save_groups reports it.
      %{store: nil} = group, {:ok, acc} ->
        {:cont, {:ok, [group | acc]}}

      group, {:ok, acc} ->
        case Client.list_items(group.store.uuid) do
          {:ok, listed} ->
            items =
              Enum.reject(group.items, fn %{ingredient: i} ->
                (i.key || i.custom_name) in listed
              end)

            {:cont, {:ok, [%{group | items: items} | acc]}}

          {:error, reason} ->
            {:halt, {:error, "#{group.store.name}: #{reason}"}}
        end
    end)
  end
end
