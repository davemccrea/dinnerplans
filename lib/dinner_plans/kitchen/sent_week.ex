defmodule DinnerPlans.Kitchen.SentWeek do
  @moduledoc "When a week's shopping list was last sent to Bring!, and how many items went."
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "sent_weeks"
    repo DinnerPlans.Repo
  end

  actions do
    defaults [:read]

    create :record do
      accept [:monday, :item_count]
      upsert? true
      upsert_identity :unique_monday
      upsert_fields [:item_count, :sent_at]
      change set_attribute(:sent_at, &DateTime.utc_now/0)
    end
  end

  multitenancy do
    strategy :attribute
    attribute :account_id
  end

  attributes do
    uuid_primary_key :id
    attribute :account_id, :uuid, allow_nil?: false
    attribute :monday, :date, allow_nil?: false, public?: true
    attribute :item_count, :integer, allow_nil?: false, public?: true
    attribute :sent_at, :utc_datetime_usec, allow_nil?: false, public?: true
  end

  identities do
    identity :unique_monday, [:monday]
  end
end
