defmodule Easymeals.Kitchen.Meal do
  @moduledoc "A dinner the family cooks: a title, ingredients, notes, recipe links and recipe files."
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

    read :search do
      argument :query, :string, default: ""

      filter expr(
               is_nil(^arg(:query)) or
                 contains(string_downcase(title), string_downcase(^arg(:query)))
             )

      prepare build(sort: [title: :asc])
    end

    create :create do
      accept [:title, :notes, :links]
      argument :meal_ingredients, {:array, :map}
      change Easymeals.Kitchen.Changes.CleanLinks

      change manage_relationship(:meal_ingredients,
               type: :direct_control,
               order_is_key: :position
             )
    end

    update :update do
      accept [:title, :notes, :links]
      argument :meal_ingredients, {:array, :map}
      require_atomic? false
      change Easymeals.Kitchen.Changes.CleanLinks

      change manage_relationship(:meal_ingredients,
               type: :direct_control,
               order_is_key: :position
             )
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :title, :string, allow_nil?: false, public?: true
    attribute :notes, :string, public?: true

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
    has_many :planned_days, Easymeals.Kitchen.PlannedDay
  end

  # A planned day counts as cooked once it arrives; the app doesn't record what was really cooked.
  aggregates do
    count :times_cooked, :planned_days, filter: expr(date <= today())
    max :last_cooked_on, :planned_days, :date, filter: expr(date <= today())
  end
end
