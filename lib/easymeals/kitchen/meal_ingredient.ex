defmodule Easymeals.Kitchen.MealIngredient do
  @moduledoc """
  One ingredient row of a meal, with its free-text amount (Bring!'s specification).
  The row names its ingredient; the name becomes the catalog item with that en-GB
  name, or a new custom ingredient.
  """
  use Ash.Resource,
    otp_app: :easymeals,
    domain: Easymeals.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "meal_ingredients"
    repo Easymeals.Repo

    references do
      reference :meal, on_delete: :delete
    end
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      primary? true
      accept [:amount, :position]
      argument :ingredient_name, :string, allow_nil?: false
      change Easymeals.Kitchen.Changes.FindOrCreateIngredient
    end

    update :update do
      primary? true
      accept [:amount, :position]
      argument :ingredient_name, :string, allow_nil?: false
      require_atomic? false
      change Easymeals.Kitchen.Changes.FindOrCreateIngredient
    end
  end

  multitenancy do
    strategy :attribute
    attribute :account_id
  end

  attributes do
    uuid_primary_key :id
    attribute :account_id, :uuid, allow_nil?: false
    attribute :amount, :string, public?: true
    attribute :position, :integer, allow_nil?: false, public?: true
  end

  relationships do
    belongs_to :meal, Easymeals.Kitchen.Meal, allow_nil?: false, public?: true
    belongs_to :ingredient, Easymeals.Kitchen.Ingredient, allow_nil?: false, public?: true
  end

  calculations do
    calculate :ingredient_name, :string, expr(ingredient.name)
  end
end
