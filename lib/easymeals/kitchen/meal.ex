defmodule Easymeals.Kitchen.Meal do
  @moduledoc "A dinner the family cooks: a title, ingredients, recipe links and recipe files."
  use Ash.Resource,
    otp_app: :easymeals,
    domain: Easymeals.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "meals"
    repo Easymeals.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:title, :links]
      argument :ingredients, {:array, :map}, default: []
      change Easymeals.Kitchen.Changes.CleanLinks
      change Easymeals.Kitchen.Changes.SetIngredients
    end

    update :update do
      accept [:title, :links]
      argument :ingredients, {:array, :map}, default: []
      require_atomic? false
      change Easymeals.Kitchen.Changes.CleanLinks
      change Easymeals.Kitchen.Changes.SetIngredients
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true

    attribute :links, {:array, :string},
      default: [],
      allow_nil?: false,
      public?: true,
      # Blank rows arrive as nil; CleanLinks drops them before saving.
      constraints: [nil_items?: true]

    timestamps()
  end

  relationships do
    has_many :meal_ingredients, Easymeals.Kitchen.MealIngredient, sort: [position: :asc]
    has_many :files, Easymeals.Kitchen.MealFile, read_action: :list, sort: [filename: :asc]
  end
end
