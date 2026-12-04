defmodule DinnerPlans.Kitchen.Meal do
  @moduledoc "A dinner the family cooks: a title, ingredients, notes, recipe links and recipe files."
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub]

  require Ash.Query

  postgres do
    table "meals"
    repo DinnerPlans.Repo
  end

  actions do
    defaults [:read, :destroy]

    read :search do
      argument :query, :string, default: ""

      argument :sort, :atom,
        default: :title,
        constraints: [
          one_of: [:title, :least_cooked, :most_cooked, :longest_ago, :fewest_ingredients]
        ]

      pagination offset?: true, countable: true, required?: false, default_limit: 20

      # Every typed word must be in the title or one of the ingredients.
      prepare fn query, _context ->
        (query.arguments.query || "")
        |> String.downcase()
        |> String.split()
        |> Enum.reduce(query, fn word, query ->
          Ash.Query.filter(
            query,
            contains(string_downcase(title), ^word) or
              exists(meal_ingredients, contains(string_downcase(ingredient_name), ^word))
          )
        end)
      end

      prepare fn query, _context ->
        sort =
          case query.arguments.sort do
            :least_cooked -> [times_cooked: :asc]
            :most_cooked -> [times_cooked: :desc]
            :longest_ago -> [last_cooked_on: :asc_nils_first]
            :fewest_ingredients -> [ingredient_count: :asc]
            _ -> []
          end

        Ash.Query.sort(query, sort ++ [title: :asc])
      end
    end

    create :create do
      accept [:title, :notes, :links]
      argument :meal_ingredients, {:array, :map}
      change DinnerPlans.Kitchen.Changes.CleanLinks

      change manage_relationship(:meal_ingredients,
               type: :direct_control,
               order_is_key: :position
             )
    end

    update :update do
      accept [:title, :notes, :links]
      argument :meal_ingredients, {:array, :map}
      require_atomic? false
      change DinnerPlans.Kitchen.Changes.CleanLinks

      change manage_relationship(:meal_ingredients,
               type: :direct_control,
               order_is_key: :position
             )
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
    has_many :meal_ingredients, DinnerPlans.Kitchen.MealIngredient, sort: [position: :asc]
    has_many :files, DinnerPlans.Kitchen.MealFile, read_action: :list, sort: [filename: :asc]
    has_many :planned_days, DinnerPlans.Kitchen.PlannedDay
  end

  # A planned day counts as cooked once it arrives; the app doesn't record what was really cooked.
  aggregates do
    count :times_cooked, :planned_days, filter: expr(date <= today())
    max :last_cooked_on, :planned_days, :date, filter: expr(date <= today())
    count :ingredient_count, :meal_ingredients, filter: expr(is_nil(heading))
  end
end
