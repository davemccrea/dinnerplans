defmodule DinnerPlans.Kitchen.PlannedDay do
  @moduledoc """
  One dinner planned for a date: a meal, or eating out. A date can hold several meals
  (curry and naan) but eating out stands alone. Deleting the meal takes it off its days.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    fragments: [DinnerPlans.Kitchen.HouseholdOwned]

  postgres do
    table "planned_days"
    repo DinnerPlans.Repo

    references do
      reference :meal, on_delete: :delete
    end
  end

  actions do
    defaults [:read, :destroy]

    read :week do
      argument :monday, :date, allow_nil?: false
      filter expr(date >= ^arg(:monday) and date <= date_add(^arg(:monday), 6, :day))
      prepare build(sort: [date: :asc, inserted_at: :asc])
    end

    read :dinners do
      description "Days with a meal planned from `from` to `to`, oldest first, with the meal."
      argument :from, :date, allow_nil?: false
      argument :to, :date, allow_nil?: false
      filter expr(date >= ^arg(:from) and date <= ^arg(:to) and not is_nil(meal_id))
      prepare build(load: [:meal], sort: [date: :asc, inserted_at: :asc])
    end

    create :plan do
      description "Adds a meal to the date, or makes it eating out."
      accept [:date, :meal_id, :eating_out]
      change DinnerPlans.Kitchen.Changes.MakeRoom
    end

    action :shopping_list, {:array, :map} do
      description """
      The week's ingredients, less the skipped planned meals, merged by ingredient, plus
      the always-add items if asked, grouped by the Bring! list (shop) they go to:
      `[%{store: %BringList{} | nil, items: [item]}]`, where an item is `%{ingredient: _,
      details: _, always_add?: _, leave_off?: _, changed?: _, sent?: _}`. `changed?`: new or
      changed since the week was last sent (all of it, if never); `sent?`: on Bring! as it is now.
      """

      argument :monday, :date, allow_nil?: false
      argument :skip_planned, {:array, :uuid}, default: []
      argument :include_always_add, :boolean, default: false
      run DinnerPlans.Kitchen.ShoppingList
    end

    action :send_to_bring do
      description """
      Puts the week's shopping list's changed items, less the skipped planned meals, on each
      store's Bring! list; `toggled` items flip their tick (see ShoppingList.ticked?/2).
      """

      argument :monday, :date, allow_nil?: false
      argument :skip_planned, {:array, :uuid}, default: []
      argument :toggled, {:array, :uuid}, default: []
      argument :include_always_add, :boolean, default: false
      run DinnerPlans.Kitchen.SendToBring
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :date, :date, allow_nil?: false, public?: true

    # Not cooking at home, instead of any meal.
    attribute :eating_out, :boolean, allow_nil?: false, default: false, public?: true

    # Keeps a day's meals in the order they were added.
    create_timestamp :inserted_at
  end

  relationships do
    belongs_to :meal, DinnerPlans.Kitchen.Meal, public?: true
  end
end
