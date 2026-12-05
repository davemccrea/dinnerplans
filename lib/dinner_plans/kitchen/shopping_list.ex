defmodule DinnerPlans.Kitchen.ShoppingList do
  @moduledoc """
  The week's dinners' ingredients merged by ingredient and, if asked, the always-add items not
  already among them, grouped by the Bring! list (shop) they go to. In each shop they follow
  Bring!'s catalog sections, custom ones last; left-off ones last in their section. An ingredient
  without a store goes to the default list; a nil store means no lists are synced.

  Each item says whether it changed since the week was last sent, and whether it is on
  Bring! already as it is now; see `ticked?/2` for which items the next send puts out.
  """
  use Ash.Resource.Actions.Implementation

  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.SentWeek

  @impl true
  def run(input, _opts, context) do
    %{monday: monday, skip_planned: skip_planned, include_always_add: include_always_add} =
      input.arguments

    opts = Ash.Context.to_opts(context)
    default = Kitchen.default_bring_list!(opts)

    dinners =
      monday
      |> Kitchen.list_week!(
        [load: [meal: [meal_ingredients: [ingredient: [:name, :section_name, :store_list]]]]] ++
          opts
      )
      |> Enum.filter(&(&1.meal && &1.id not in skip_planned))
      |> Enum.flat_map(& &1.meal.meal_ingredients)
      |> Enum.reject(&is_nil(&1.ingredient))
      |> Enum.group_by(& &1.ingredient.id)
      |> Enum.map(fn {_id, [first | _] = rows} ->
        details = rows |> Enum.map(& &1.details) |> Enum.reject(&is_nil/1)

        %{
          ingredient: first.ingredient,
          details: if(details != [], do: Enum.join(details, " + ")),
          always_add?: false,
          leave_off?: first.ingredient.leave_off
        }
      end)

    in_dinners = MapSet.new(dinners, & &1.ingredient.id)

    always_add =
      if include_always_add do
        for always_add <-
              Kitchen.list_always_add!([load: [:name, :section_name, :store_list]] ++ opts),
            always_add.id not in in_dinners,
            do: %{ingredient: always_add, details: nil, always_add?: true, leave_off?: false}
      else
        []
      end

    (dinners ++ always_add)
    # Integers sort before nil, so custom ingredients (no section) come last.
    # Left-off items last in their section: likely at home, there to check.
    |> Enum.sort_by(
      &{&1.ingredient.section_position, &1.leave_off?, String.downcase(&1.ingredient.name)}
    )
    # By uuid: the same list loaded through different ingredients needn't compare equal.
    |> Enum.group_by(&store_uuid(&1.ingredient.store_list || default))
    |> Enum.map(fn {_uuid, [first | _] = items} ->
      %{store: first.ingredient.store_list || default, items: items}
    end)
    |> Enum.sort_by(&((&1.store && &1.store.name) || ""))
    |> with_sent_state(Kitchen.get_sent_week!(monday, opts))
    |> then(&{:ok, &1})
  end

  @doc """
  Whether an item not yet sent is ticked to go out: left-off ones only once `toggled`, the
  rest unless `toggled` off.
  """
  def ticked?(item, toggled), do: item.leave_off? == item.ingredient.id in toggled

  @doc "How many items the next send puts on Bring!: the changed ones that are ticked."
  def to_send(groups, toggled),
    do:
      Enum.sum_by(groups, fn g -> Enum.count(g.items, &(&1.changed? and ticked?(&1, toggled))) end)

  defp with_sent_state(groups, sent_week) do
    changed = SentWeek.changed(sent_week, groups)
    sent_ids = MapSet.new((sent_week && sent_week.sent_ids) || [])

    for group <- groups do
      items =
        for item <- group.items do
          changed? = item.ingredient.id in changed

          Map.merge(item, %{
            changed?: changed?,
            sent?: !changed? and item.ingredient.id in sent_ids
          })
        end

      %{group | items: items}
    end
  end

  defp store_uuid(nil), do: nil
  defp store_uuid(store), do: store.uuid
end
