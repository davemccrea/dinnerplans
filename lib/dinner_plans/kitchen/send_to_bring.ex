defmodule DinnerPlans.Kitchen.SendToBring do
  @moduledoc """
  Puts each item of the week's shopping list on its store's Bring! list and
  remembers that the week was sent. Stops at the first list that fails.

  Once a week is sent, only items new or changed since are sent again, so nothing
  already ticked off in Bring! comes back. A dinner taken out of the plan is not
  taken off Bring!.

  An always-add item that isn't in any dinner and is already on its Bring! list is left
  alone, so its details (typed in Bring!) aren't wiped.
  """
  use Ash.Resource.Actions.Implementation

  alias DinnerPlans.Accounts
  alias DinnerPlans.Bring.Client
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.SentWeek

  @impl true
  def run(input, _opts, context) do
    %{
      monday: monday,
      skip_planned: skip_planned,
      skip_ingredients: skip,
      include_always_add: include_always_add
    } = input.arguments

    opts = Ash.Context.to_opts(context)

    sent_week = Kitchen.get_sent_week!(monday, opts)
    chosen = Kitchen.shopping_list!(monday, skip_planned, include_always_add, opts)
    changed = SentWeek.changed(sent_week, chosen)

    groups =
      chosen
      |> Enum.map(fn group ->
        %{
          group
          | items:
              Enum.filter(
                group.items,
                &(&1.ingredient.id in changed and &1.ingredient.id not in skip)
              )
        }
      end)

    # Only what went out (or was already listed) is remembered, so days and items left
    # out this time still count as new later.
    seen = Map.merge((sent_week && sent_week.items) || %{}, SentWeek.snapshot(groups))

    with {:ok, session} <- Accounts.bring_session(context.actor.id),
         {:ok, groups} <- drop_listed_always_add(session, groups),
         :ok <- save_groups(session, groups) do
      ids = for group <- groups, item <- group.items, do: item.ingredient.id
      sent_before = (sent_week && sent_week.item_count) || 0
      sent_ids = Enum.uniq(((sent_week && sent_week.sent_ids) || []) ++ ids)

      Kitchen.record_sent_week!(
        monday,
        sent_before + length(ids),
        seen,
        %{sent_ids: sent_ids},
        opts
      )

      :ok
    end
  end

  defp drop_listed_always_add(session, groups) do
    groups
    |> Enum.reduce_while({:ok, []}, fn
      # No lists synced; save_groups reports it.
      %{store: nil} = group, {:ok, acc} ->
        {:cont, {:ok, [group | acc]}}

      group, {:ok, acc} ->
        if Enum.any?(group.items, & &1.always_add?),
          do: drop_listed(session, group, acc),
          else: {:cont, {:ok, [group | acc]}}
    end)
    |> then(fn
      {:ok, groups} -> {:ok, Enum.reverse(groups)}
      error -> error
    end)
  end

  defp drop_listed(session, group, acc) do
    case Client.list_items(session, group.store.uuid) do
      {:ok, listed} ->
        items =
          Enum.reject(group.items, &(&1.always_add? and bring_name(&1.ingredient) in listed))

        {:cont, {:ok, [%{group | items: items} | acc]}}

      {:error, reason} ->
        {:halt, {:error, "#{group.store.name}: #{reason}"}}
    end
  end

  defp bring_name(ingredient), do: ingredient.key || ingredient.custom_name

  @doc "Saves `[%{store: _, items: [%{ingredient: _, details: _}]}]` to Bring!, skipping empty groups."
  def save_groups(session, groups) do
    groups
    |> Enum.reject(&(&1.items == []))
    |> Enum.reduce_while(:ok, fn
      %{store: nil}, _ ->
        {:halt, {:error, "no Bring! lists yet; sync them in Settings"}}

      %{store: store, items: group_items}, _ ->
        items =
          Enum.map(group_items, fn item ->
            %{name: bring_name(item.ingredient), specification: item.details}
          end)

        with :ok <- Client.save_items(session, store.uuid, items),
             :ok <- save_looks(session, store.uuid, group_items) do
          {:cont, :ok}
        else
          {:error, reason} -> {:halt, {:error, "#{store.name}: #{reason}"}}
        end
    end)
  end

  # Bring! keeps a custom item's icon and section per list, so each send sets them on the list
  # it goes to; one request per customized item.
  defp save_looks(session, list_uuid, items) do
    items
    |> Enum.map(& &1.ingredient)
    |> Enum.filter(&(&1.key == nil and (&1.icon_key || &1.section_key)))
    |> Enum.reduce_while(:ok, fn i, :ok ->
      case Client.save_item_details(session, list_uuid, i.custom_name, i.icon_key, i.section_key) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end
end
