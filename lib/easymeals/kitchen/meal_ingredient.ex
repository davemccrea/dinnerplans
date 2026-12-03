defmodule Easymeals.Kitchen.MealIngredient do
  @moduledoc "One ingredient row of a meal, with its free-text amount (Bring!'s specification)."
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
    defaults [:read, :destroy, create: [:meal_id, :ingredient_id, :amount, :position]]
  end

  attributes do
    uuid_primary_key :id
    attribute :amount, :string, public?: true
    attribute :position, :integer, allow_nil?: false, public?: true
  end

  relationships do
    belongs_to :meal, Easymeals.Kitchen.Meal, allow_nil?: false, public?: true
    belongs_to :ingredient, Easymeals.Kitchen.Ingredient, allow_nil?: false, public?: true
  end
end
