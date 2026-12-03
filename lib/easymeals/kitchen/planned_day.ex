defmodule Easymeals.Kitchen.PlannedDay do
  @moduledoc "The lunch or dinner planned for one date. Deleting the meal empties the slot."
  use Ash.Resource,
    otp_app: :easymeals,
    domain: Easymeals.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "planned_days"
    repo Easymeals.Repo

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

    create :plan do
      accept [:date, :slot, :meal_id]
      upsert? true
      upsert_identity :unique_date_slot
      upsert_fields [:meal_id]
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
      run Easymeals.Kitchen.ShoppingList
    end

    action :send_to_bring do
      description "Puts the week's shopping list, less the skipped planned meals and ingredients, on each store's Bring! list."
      argument :monday, :date, allow_nil?: false
      argument :skip_planned, {:array, :uuid}, default: []
      argument :skip_ingredients, {:array, :uuid}, default: []
      argument :include_staples, :boolean, default: false
      run Easymeals.Kitchen.SendToBring
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :date, :date, allow_nil?: false, public?: true

    attribute :slot, :atom,
      constraints: [one_of: [:lunch, :dinner]],
      default: :dinner,
      allow_nil?: false,
      public?: true
  end

  relationships do
    belongs_to :meal, Easymeals.Kitchen.Meal, public?: true
  end

  identities do
    identity :unique_date_slot, [:date, :slot]
  end
end
