defmodule DinnerPlans.Kitchen.Ingredient do
  @moduledoc """
  A Bring! catalog item, identified by its Bring! key (German, e.g. `Zwiebeln`) and in
  one of Bring!'s sections, or a custom ingredient with no key and no section. One store list per ingredient; nil means
  the default list.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    fragments: [DinnerPlans.Kitchen.HouseholdOwned]

  require Ash.Query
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
      accept [:key, :names, :section_names, :section_key, :section_position]
      upsert? true
      upsert_identity :unique_key
      upsert_fields [:names, :section_names, :section_key, :section_position]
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

    update :customize do
      description "Gives a custom ingredient a catalog item's icon and a catalog section in Bring!, and that section here."
      accept [:icon_key, :section_key]
      require_atomic? false
      validate attribute_equals(:key, nil), message: "only a custom ingredient can be customized"

      change fn changeset, context ->
        if Ash.Changeset.changing_attribute?(changeset, :section_key),
          do: copy_section(changeset, Ash.Context.to_opts(context)),
          else: changeset
      end
    end

    update :set_store do
      accept [:store_list_id]
    end

    read :always_add do
      description "Ingredients bought most weeks, whatever the meals."
      filter expr(always_add == true)
    end

    read :leave_off do
      description "Ingredients the household usually has, left unticked on the shopping list."
      filter expr(leave_off == true)
    end

    # Always add puts an item on every list and leave off starts it unticked, so one unmarks the other.
    update :set_always_add do
      accept [:always_add]
      change set_attribute(:leave_off, false), where: attribute_equals(:always_add, true)
    end

    update :set_leave_off do
      accept [:leave_off]
      change set_attribute(:always_add, false), where: attribute_equals(:leave_off, true)
    end

    action :mark_always_add, :struct do
      description "Marks the ingredient with this name as always add, creating a custom one if none matches."
      constraints instance_of: __MODULE__
      argument :name, :string, allow_nil?: false

      run fn input, context ->
        opts = Ash.Context.to_opts(context)

        DinnerPlans.Kitchen.set_always_add(
          __MODULE__.named!(input.arguments.name, opts),
          true,
          opts
        )
      end
    end

    action :mark_leave_off, :struct do
      description "Marks the ingredient with this name as leave off, creating a custom one if none matches."
      constraints instance_of: __MODULE__
      argument :name, :string, allow_nil?: false

      run fn input, context ->
        opts = Ash.Context.to_opts(context)

        DinnerPlans.Kitchen.set_leave_off(
          __MODULE__.named!(input.arguments.name, opts),
          true,
          opts
        )
      end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :key, :string, public?: true
    attribute :names, :map, default: %{}, allow_nil?: false, public?: true
    attribute :custom_name, :string, public?: true

    # Bring!'s catalog section ("Fruits & Vegetables"), in Bring!'s order; nil for a custom one.
    attribute :section_names, :map, default: %{}, allow_nil?: false, public?: true
    attribute :section_position, :integer, public?: true

    # Bring!'s German section id ("Zutaten & Gewürze"); chosen for a custom ingredient.
    attribute :section_key, :string, public?: true

    # A custom ingredient's look in Bring!: the key of the catalog item whose icon it borrows.
    attribute :icon_key, :string, public?: true
    attribute :always_add, :boolean, default: false, allow_nil?: false, public?: true
    attribute :leave_off, :boolean, default: false, allow_nil?: false, public?: true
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

    calculate :section_name,
              :string,
              expr(
                fragment("(? ->> ?::text)", section_names, ^actor(:locale)) ||
                  fragment("(?->>'en-GB')", section_names)
              ) do
      description "The Bring! catalog section in the actor account's language; nil for a custom ingredient."
    end
  end

  identities do
    identity :unique_key, [:key]
  end

  # The section's names and place in Bring!'s order, from the catalog items in it. Some items
  # are only in one language's catalog, so the names are merged from all of them.
  defp copy_section(changeset, opts) do
    key = Ash.Changeset.get_attribute(changeset, :section_key)

    items =
      if key,
        do:
          __MODULE__
          |> Ash.Query.filter(section_key == ^key and not is_nil(key))
          |> Ash.read!(opts),
        else: []

    Ash.Changeset.force_change_attributes(changeset, %{
      section_names: items |> Enum.map(& &1.section_names) |> Enum.reduce(%{}, &Map.merge/2),
      section_position: Enum.find_value(items, & &1.section_position)
    })
  end

  @doc "The catalog's sections, in Bring!'s order, as `%{key: _, name: _}`. Needs `:section_name` loaded."
  def sections(ingredients) do
    # An item only in another language's catalog has no name for this one: take any that has.
    for(%{key: k, section_key: s} = i <- ingredients, k && s, do: i)
    |> Enum.group_by(& &1.section_key)
    |> Enum.map(fn {key, [first | _] = items} ->
      %{
        key: key,
        position: first.section_position,
        name: Enum.find_value(items, & &1.section_name)
      }
    end)
    |> Enum.sort_by(& &1.position)
    |> Enum.map(&Map.take(&1, [:key, :name]))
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
