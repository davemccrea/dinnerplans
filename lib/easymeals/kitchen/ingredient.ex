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

    create :create_custom do
      accept [:custom_name]
      validate present(:custom_name)
    end

    update :set_store do
      accept [:store_list_id]
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :key, :string, public?: true
    attribute :names, :map, default: %{}, allow_nil?: false, public?: true
    attribute :custom_name, :string, public?: true
  end

  relationships do
    belongs_to :store_list, Easymeals.Kitchen.BringList,
      attribute_type: :string,
      source_attribute: :store_list_id,
      destination_attribute: :uuid,
      public?: true
  end

  identities do
    identity :unique_key, [:key]
  end

  @doc "The ingredient's name in a language, or its typed name if it's custom."
  def name(ingredient, locale \\ "en-GB"),
    do: ingredient.custom_name || ingredient.names[locale] || ingredient.key
end
