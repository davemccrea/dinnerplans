defmodule DinnerPlans.Kitchen.Ingredient do
  @moduledoc """
  A Bring! catalog item, identified by its Bring! key (German, e.g. `Zwiebeln`),
  or a custom ingredient with no key. One store list per ingredient; nil means
  the default list.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    fragments: [DinnerPlans.Kitchen.HouseholdOwned]

  require Ash.Sort

  postgres do
    table "ingredients"
    repo DinnerPlans.Repo

    references do
      reference :store_list, on_delete: :nilify
    end
  end

  actions do
    defaults [:read, :destroy]

    create :import_catalog_item do
      accept [:key, :names]
      upsert? true
      upsert_identity :unique_key
      upsert_fields [:names]
    end

    read :by_name do
      description "The catalog or custom ingredient with this name in any offered language, any case; the actor's language wins a tie."
      argument :name, :string, allow_nil?: false
      get? true

      filter expr(
               string_downcase(name) == string_downcase(^arg(:name)) or
                 fragment(
                   "EXISTS (SELECT 1 FROM jsonb_each_text(?) WHERE lower(value) = lower(?))",
                   names,
                   ^arg(:name)
                 )
             )

      # One word can name different items in each language: prefer the one the user sees.
      prepare fn query, _context ->
        typed = String.downcase(Ash.Query.get_argument(query, :name))

        query
        |> Ash.Query.sort([
          {Ash.Sort.expr_sort(string_downcase(name) == ^typed, :boolean), :desc}
        ])
        |> Ash.Query.limit(1)
      end
    end

    create :create_custom do
      accept [:custom_name]
      validate present(:custom_name)
    end

    update :set_store do
      accept [:store_list_id]
    end

    read :staples do
      description "Ingredients bought most weeks, whatever the meals."
      filter expr(staple == true)
    end

    read :pantry do
      description "Ingredients the household usually has, left unticked on the shopping list."
      filter expr(pantry == true)
    end

    # A staple is bought every week and pantry is usually at home, so one unmarks the other.
    update :set_staple do
      accept [:staple]
      change set_attribute(:pantry, false), where: attribute_equals(:staple, true)
    end

    update :set_pantry do
      accept [:pantry]
      change set_attribute(:staple, false), where: attribute_equals(:pantry, true)
    end

    action :add_staple, :struct do
      description "Marks the ingredient with this name as a staple, creating a custom one if none matches."
      constraints instance_of: __MODULE__
      argument :name, :string, allow_nil?: false

      run fn input, context ->
        opts = Ash.Context.to_opts(context)
        DinnerPlans.Kitchen.set_staple(__MODULE__.named!(input.arguments.name, opts), true, opts)
      end
    end

    action :add_pantry, :struct do
      description "Marks the ingredient with this name as pantry, creating a custom one if none matches."
      constraints instance_of: __MODULE__
      argument :name, :string, allow_nil?: false

      run fn input, context ->
        opts = Ash.Context.to_opts(context)
        DinnerPlans.Kitchen.set_pantry(__MODULE__.named!(input.arguments.name, opts), true, opts)
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :key, :string, public?: true
    attribute :names, :map, default: %{}, allow_nil?: false, public?: true
    attribute :custom_name, :string, public?: true
    attribute :staple, :boolean, default: false, allow_nil?: false, public?: true
    attribute :pantry, :boolean, default: false, allow_nil?: false, public?: true
  end

  relationships do
    belongs_to :store_list, DinnerPlans.Kitchen.BringList, public?: true
  end

  calculations do
    calculate :name,
              :string,
              expr(
                custom_name || fragment("(? ->> ?::text)", names, ^actor(:locale)) ||
                  fragment("(?->>'en-GB')", names) || key
              ) do
      description "The catalog name in the actor account's language (en-GB without one), or the typed name of a custom ingredient."
    end
  end

  identities do
    identity :unique_key, [:key]
  end

  @doc "The ingredient with this name in either language, or a new custom one."
  def named!(name, opts) do
    name = String.trim(name)

    DinnerPlans.Kitchen.find_ingredient_by_name!(name, opts) ||
      DinnerPlans.Kitchen.create_custom_ingredient!(name, opts)
  end

  @doc """
  Each ingredient's name as shown, with every name it can be found by: both
  languages, lowercased. Needs `:name` loaded.
  """
  def aliases(ingredients) do
    for ingredient <- ingredients,
        do:
          {ingredient.name,
           Enum.uniq(
             Enum.map([ingredient.name | Map.values(ingredient.names)], &String.downcase/1)
           )}
  end

  @doc "Up to six names from `aliases/1` containing `typed`, the ones starting with it first."
  def matches(typed, aliases) do
    query = String.downcase(String.trim(typed))

    if query == "",
      do: [],
      else:
        for(
          {name, names} <- aliases,
          Enum.any?(names, &String.contains?(&1, query)),
          do: {!Enum.any?(names, &String.starts_with?(&1, query)), name}
        )
        |> Enum.sort()
        |> Enum.map(&elem(&1, 1))
        |> Enum.uniq()
        |> Enum.take(6)
  end
end
