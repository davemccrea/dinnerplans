defmodule DinnerPlans.Kitchen.Meal do
  @moduledoc "A dinner the family cooks: a title, ingredients, notes, recipe links and recipe files."
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    fragments: [DinnerPlans.Kitchen.HouseholdOwned],
    extensions: [AshOban]

  require Ash.Query

  postgres do
    table "meals"
    repo DinnerPlans.Repo
  end

  oban do
    triggers do
      # Saving runs it at once; the hourly scheduler catches the rest, older meals included.
      trigger :estimate_nutrition do
        action :estimate_nutrition
        where expr(is_nil(nutrition_estimated_at))
        scheduler_cron "0 * * * *"
        queue :default
        max_attempts 3
        on_error :give_up_nutrition

        list_tenants fn ->
          DinnerPlans.Accounts.list_signed_in_accounts!()
          |> Enum.map(& &1.household_id)
          |> Enum.uniq()
        end

        worker_module_name DinnerPlans.Kitchen.Meal.AshOban.Worker.EstimateNutrition
        scheduler_module_name DinnerPlans.Kitchen.Meal.AshOban.Scheduler.EstimateNutrition
      end
    end
  end

  actions do
    defaults [:read, :destroy]

    read :search do
      argument :query, :string, default: ""

      argument :sort, :atom,
        default: :title,
        constraints: [
          one_of: [
            :title,
            :times_cooked,
            :last_cooked_on,
            :ingredient_count,
            :kcal,
            :protein_g,
            :protein_per_100_kcal
          ]
        ]

      argument :order, :atom, default: :asc, constraints: [one_of: [:asc, :desc]]

      # The account's own date, needed to sort by times cooked or last cooked.
      argument :today, :date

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
        dir = query.arguments.order

        today = %{today: Ash.Query.get_argument(query, :today)}

        sort =
          case query.arguments.sort do
            # Never cooked counts as longest ago.
            :last_cooked_on ->
              [
                last_cooked_on:
                  {today, if(dir == :asc, do: :asc_nils_first, else: :desc_nils_last)}
              ]

            :times_cooked ->
              [times_cooked: {today, if(dir == :asc, do: :asc_nils_last, else: :desc_nils_last)}]

            # Meals without an estimate last, whichever way.
            field ->
              [{field, if(dir == :asc, do: :asc_nils_last, else: :desc_nils_last)}]
          end

        Ash.Query.sort(query, sort ++ [title: :asc])
      end
    end

    create :create do
      accept [:title, :notes, :links, :serves]
      argument :meal_ingredients, {:array, :map}
      change DinnerPlans.Kitchen.Changes.CleanLinks

      change manage_relationship(:meal_ingredients,
               type: :direct_control,
               order_is_key: :position
             )

      # New recipe files, `%{filename: _, data: _}`, saved with the meal so the nutrition
      # estimate the save starts sees the new PDFs.
      argument :files, {:array, :map}, default: []
      change manage_relationship(:files, type: :create, on_no_match: {:create, :create})

      change DinnerPlans.Kitchen.Changes.NutritionInput
      change run_oban_trigger(:estimate_nutrition)
    end

    update :update do
      accept [:title, :notes, :links, :serves]
      argument :meal_ingredients, {:array, :map}
      require_atomic? false
      change DinnerPlans.Kitchen.Changes.CleanLinks

      change manage_relationship(:meal_ingredients,
               type: :direct_control,
               order_is_key: :position
             )

      # New recipe files, `%{filename: _, data: _}`, saved with the meal so the nutrition
      # estimate the save starts sees the new PDFs.
      argument :files, {:array, :map}, default: []
      change manage_relationship(:files, type: :create, on_no_match: {:create, :create})

      change DinnerPlans.Kitchen.Changes.NutritionInput
      change run_oban_trigger(:estimate_nutrition)
    end

    update :estimate_nutrition do
      require_atomic? false
      change DinnerPlans.Kitchen.Changes.NutritionInput

      # A meal without ingredients or recipe PDFs is done at once, with no numbers.
      change fn changeset, context ->
        pdfs =
          DinnerPlans.Kitchen.MealFile
          |> Ash.Query.filter(meal_id == ^changeset.data.id and content_type == "application/pdf")
          |> Ash.Query.select([:data])
          |> Ash.read!(Ash.Context.to_opts(context))
          |> Enum.map(& &1.data)

        result =
          case {Ash.Changeset.get_attribute(changeset, :nutrition_input), pdfs} do
            {nil, []} ->
              {:ok, %{}}

            {input, pdfs} ->
              DinnerPlans.Claude.estimate_nutrition(
                input || "",
                Ash.Changeset.get_attribute(changeset, :serves),
                pdfs
              )
          end

        case result do
          {:ok, numbers} ->
            # ponytail: a save during the call gets this older estimate; compare inputs if it bites.
            changeset
            |> Ash.Changeset.force_change_attributes(numbers)
            |> Ash.Changeset.force_change_attribute(:nutrition_estimated_at, DateTime.utc_now())

          {:error, message} ->
            Ash.Changeset.add_error(changeset, message)
        end
      end
    end

    # A recipe PDF came or went: estimate again.
    update :forget_nutrition do
      require_atomic? false

      change fn changeset, _context ->
        Ash.Changeset.force_change_attributes(
          changeset,
          Map.new(~w(nutrition_estimated_at kcal protein_g carbs_g fat_g fiber_g)a, &{&1, nil})
        )
      end

      change run_oban_trigger(:estimate_nutrition)
    end

    # After the last failed try: no estimate until the ingredients change.
    update :give_up_nutrition do
      change set_attribute(:nutrition_estimated_at, &DateTime.utc_now/0)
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

    # How many portions the ingredients make, leftovers for lunch included.
    attribute :serves, :integer do
      allow_nil? false
      default 4
      constraints min: 1, max: 24
      public? true
    end

    # Claude's estimate per serving, from nutrition_input; nil until made, or with no ingredients.
    attribute :nutrition_input, :string
    attribute :nutrition_estimated_at, :utc_datetime_usec
    attribute :kcal, :integer, public?: true
    attribute :protein_g, :integer, public?: true
    attribute :carbs_g, :integer, public?: true
    attribute :fat_g, :integer, public?: true
    attribute :fiber_g, :integer, public?: true

    timestamps()
  end

  relationships do
    has_many :meal_ingredients, DinnerPlans.Kitchen.MealIngredient, sort: [position: :asc]
    has_many :files, DinnerPlans.Kitchen.MealFile, read_action: :list, sort: [filename: :asc]
    has_many :planned_days, DinnerPlans.Kitchen.PlannedDay
  end

  # A planned day counts as cooked once it arrives; the app doesn't record what was really cooked.
  calculations do
    # `today` is the account's own date (`Accounts.today/1`): the database's would be
    # UTC's, a day off around midnight.
    calculate :times_cooked,
              :integer,
              expr(count(planned_days, query: [filter: expr(date <= ^arg(:today))])) do
      argument :today, :date, allow_nil?: false
    end

    calculate :last_cooked_on,
              :date,
              expr(max(planned_days, field: :date, query: [filter: expr(date <= ^arg(:today))])) do
      argument :today, :date, allow_nil?: false
    end

    calculate :nutrition_state,
              :atom,
              DinnerPlans.Kitchen.Calculations.NutritionState,
              constraints: [one_of: [:ready, :pending, :failed]]

    # Lean and filling at once; nil without an estimate (kcal is never 0 when there is one).
    calculate :protein_per_100_kcal,
              :float,
              expr(type(protein_g, :float) * 100 / type(kcal, :float))
  end

  aggregates do
    count :ingredient_count, :meal_ingredients, filter: expr(is_nil(heading))
  end
end
