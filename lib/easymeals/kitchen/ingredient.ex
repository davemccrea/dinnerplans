defmodule Easymeals.Kitchen.Ingredient do
  @moduledoc """
  A Bring! catalog item, identified by its Bring! key (German, e.g. `Zwiebeln`),
  or a custom ingredient with no key. One store list per ingredient; nil means
  the default list.
  """
  use Ash.Resource,
    otp_app: :easymeals,
    domain: Easymeals.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "ingredients"
    repo Easymeals.Repo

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
      # shortcut: replaces every language's name; merge the map once a second catalog is loaded.
      upsert_fields [:names]
    end

    read :by_name do
      description "The catalog or custom ingredient with this name, any case."
      argument :name, :string, allow_nil?: false
      get? true
      filter expr(string_downcase(name) == string_downcase(^arg(:name)))
      prepare build(limit: 1)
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

    update :set_staple do
      accept [:staple]
    end

    action :add_staple, :struct do
      description "Marks the ingredient with this name as a staple, creating a custom one if none matches."
      constraints instance_of: __MODULE__
      argument :name, :string, allow_nil?: false

      run fn input, _context ->
        name = String.trim(input.arguments.name)

        ingredient =
          Easymeals.Kitchen.find_ingredient_by_name!(name) ||
            Easymeals.Kitchen.create_custom_ingredient!(name)

        Easymeals.Kitchen.set_staple(ingredient, true)
      end
    end

    action :send_staples do
      description "Puts every staple on its store's Bring! list."
      run Easymeals.Kitchen.SendStaples
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :key, :string, public?: true
    attribute :names, :map, default: %{}, allow_nil?: false, public?: true
    attribute :custom_name, :string, public?: true
    attribute :staple, :boolean, default: false, allow_nil?: false, public?: true
  end

  relationships do
    belongs_to :store_list, Easymeals.Kitchen.BringList,
      attribute_type: :string,
      source_attribute: :store_list_id,
      destination_attribute: :uuid,
      public?: true
  end

  calculations do
    calculate :name, :string, expr(custom_name || fragment("(?->>'en-GB')", names) || key) do
      description "The en-GB catalog name, or the typed name of a custom ingredient."
    end
  end

  identities do
    identity :unique_key, [:key]
  end
end
