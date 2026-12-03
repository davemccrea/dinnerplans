defmodule Easymeals.Kitchen.PlannedDay do
  @moduledoc "The dinner planned for one date. Deleting the meal empties the day."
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
      accept [:date, :meal_id]
      upsert? true
      upsert_identity :unique_date
      upsert_fields [:meal_id]
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :date, :date, allow_nil?: false, public?: true
  end

  relationships do
    belongs_to :meal, Easymeals.Kitchen.Meal, public?: true
  end

  identities do
    identity :unique_date, [:date]
  end
end
