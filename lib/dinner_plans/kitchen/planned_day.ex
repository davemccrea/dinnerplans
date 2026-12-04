defmodule DinnerPlans.Kitchen.PlannedDay do
  @moduledoc """
  One dinner planned for a date: a meal, or eating out. A date can hold several meals
  (curry and naan) but eating out stands alone. Deleting the meal takes it off its days.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub]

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
      the staples if asked, grouped by
      the Bring! list (shop) they go to:
      `[%{store: %BringList{} | nil, items: [%{ingredient: _, details: _, staple?: _, pantry?: _}]}]`.
      """

      argument :monday, :date, allow_nil?: false
      argument :skip_planned, {:array, :uuid}, default: []
      argument :include_staples, :boolean, default: false
      run DinnerPlans.Kitchen.ShoppingList
    end

    action :send_to_bring do
      description "Puts the week's shopping list, less the skipped planned meals and ingredients, on each store's Bring! list."
      argument :monday, :date, allow_nil?: false
      argument :skip_planned, {:array, :uuid}, default: []
      argument :skip_ingredients, {:array, :uuid}, default: []
      argument :include_staples, :boolean, default: false
      run DinnerPlans.Kitchen.SendToBring
    end
  end

  # Every change reaches the household's open pages; see Kitchen.subscribe/1.
  pub_sub do
    module DinnerPlansWeb.Endpoint
    prefix "kitchen"
    publish_all :create, [:account_id]
    publish_all :update, [:account_id]
    publish_all :destroy, [:account_id]
  end

  multitenancy do
    strategy :attribute
    attribute :account_id
  end

  attributes do
    uuid_primary_key :id
    attribute :account_id, :uuid, allow_nil?: false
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
