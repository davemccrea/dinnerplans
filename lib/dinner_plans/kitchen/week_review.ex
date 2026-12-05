defmodule DinnerPlans.Kitchen.WeekReview do
  @moduledoc """
  What the household picked for a week's shopping list before sending it: dinners left
  out, items whose tick was flipped and whether the always-add items go too. Kept so
  the review survives leaving the page, and shared by everyone in the household.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    fragments: [DinnerPlans.Kitchen.HouseholdOwned]

  postgres do
    table "week_reviews"
    repo DinnerPlans.Repo
  end

  actions do
    defaults [:read]

    create :save do
      accept [:monday, :skip_planned, :toggled, :include_always_add]
      upsert? true
      upsert_identity :unique_monday
      upsert_fields [:skip_planned, :toggled, :include_always_add]
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :monday, :date, allow_nil?: false, public?: true
    attribute :skip_planned, {:array, :uuid}, allow_nil?: false, default: [], public?: true
    attribute :toggled, {:array, :uuid}, allow_nil?: false, default: [], public?: true
    attribute :include_always_add, :boolean, allow_nil?: false, default: false, public?: true
  end

  identities do
    identity :unique_monday, [:monday]
  end
end
