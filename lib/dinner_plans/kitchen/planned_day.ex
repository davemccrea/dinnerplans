defmodule DinnerPlans.Kitchen.PlannedDay do
  @moduledoc """
  The dinner planned for one date: a meal, or eating out. Deleting the meal empties the day.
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
      reference :meal, on_delete: :nilify
    end
  end

  actions do
    defaults [:read]

    read :week do
      argument :monday, :date, allow_nil?: false
      filter expr(date >= ^arg(:monday) and date <= date_add(^arg(:monday), 6, :day))
    end

    read :dinners do
      description "Days with a meal planned from `from` to `to`, oldest first, with the meal."
      argument :from, :date, allow_nil?: false
      argument :to, :date, allow_nil?: false
      filter expr(date >= ^arg(:from) and date <= ^arg(:to) and not is_nil(meal_id))
      prepare build(load: [:meal], sort: [date: :asc])
    end

    create :plan do
      accept [:date, :meal_id, :eating_out]
      upsert? true
      upsert_identity :unique_date
      upsert_fields [:meal_id, :eating_out]
    end

    action :shopping_list, {:array, :map} do
      description """
      The week's ingredients, less the skipped planned meals, merged by ingredient, plus
      the staples if asked, grouped by
      the Bring! list (shop) they go to:
      `[%{store: %BringList{} | nil, items: [%{ingredient: _, amount: _, staple?: _}]}]`.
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

    # Not cooking at home. Planning a meal or clearing the day sets it back to false.
    attribute :eating_out, :boolean, allow_nil?: false, default: false, public?: true
  end

  relationships do
    belongs_to :meal, DinnerPlans.Kitchen.Meal, public?: true
  end

  identities do
    identity :unique_date, [:date]
  end
end
