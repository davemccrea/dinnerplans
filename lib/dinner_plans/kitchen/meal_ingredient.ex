defmodule DinnerPlans.Kitchen.MealIngredient do
  @moduledoc """
  One ingredient row of a meal, with its free-text details (Bring!'s specification).
  The row names its ingredient; the name becomes the catalog item with that name in
  the account's language, or a new custom ingredient. A row with a heading instead (e.g. "Sauce")
  groups the rows after it and has no ingredient.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "meal_ingredients"
    repo DinnerPlans.Repo

    references do
      reference :meal, on_delete: :delete
    end
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:details, :position, :heading]
      argument :ingredient_name, :string
      change DinnerPlans.Kitchen.Changes.FindOrCreateIngredient
    end

    action :draft, {:array, :map} do
      description """
      Ingredient rows `[%{details: _, ingredient_name: _}]` drafted from a meal's `title`, or
      from a recipe's pasted list in `text`; see DraftIngredients.
      """

      argument :title, :string
      argument :text, :string
      run DinnerPlans.Kitchen.DraftIngredients
    end

    update :point_at_ingredient do
      description "Points the row at another ingredient, as when a custom one folds into the catalog."
      accept []
      argument :ingredient_id, :uuid, allow_nil?: false
      change set_attribute(:ingredient_id, arg(:ingredient_id))
    end

    update :update do
      primary? true
      accept [:details, :position, :heading]
      argument :ingredient_name, :string
      require_atomic? false
      change DinnerPlans.Kitchen.Changes.FindOrCreateIngredient
    end
  end

  multitenancy do
    strategy :attribute
    attribute :account_id
  end

  attributes do
    uuid_primary_key :id
    attribute :details, :string, public?: true
    attribute :position, :integer, allow_nil?: false, public?: true
    attribute :heading, :string, public?: true
  end

  relationships do
    belongs_to :household, DinnerPlans.Accounts.Household,
      source_attribute: :account_id,
      allow_nil?: false

    belongs_to :meal, DinnerPlans.Kitchen.Meal, allow_nil?: false, public?: true
    belongs_to :ingredient, DinnerPlans.Kitchen.Ingredient, public?: true
  end

  calculations do
    calculate :ingredient_name, :string, expr(ingredient.name)
  end
end
