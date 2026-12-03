defmodule Easymeals.Kitchen.SyncBring do
  @moduledoc "Mirrors Bring!'s lists and en-GB catalog into the database."
  use Ash.Resource.Actions.Implementation

  require Ash.Query
  alias Easymeals.Bring.Client
  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.{BringList, Ingredient}

  @locale "en-GB"

  @impl true
  def run(_input, _opts, _context) do
    with {:ok, lists} <- Client.lists(),
         {:ok, catalog} <- Client.catalog(@locale) do
      Ash.bulk_create!(lists, BringList, :upsert, return_errors?: true)

      uuids = Enum.map(lists, & &1.uuid)

      # Ingredients on a removed list fall back to the default (the FK nilifies).
      BringList
      |> Ash.Query.filter(uuid not in ^uuids)
      |> Ash.bulk_destroy!(:destroy, %{})

      unless Kitchen.default_bring_list!() do
        if first = List.first(lists),
          do: first.uuid |> Kitchen.get_bring_list!() |> Kitchen.make_default_list!()
      end

      catalog
      |> Enum.uniq_by(& &1.key)
      |> Enum.map(&%{key: &1.key, names: %{@locale => &1.name}})
      |> Ash.bulk_create!(Ingredient, :import_catalog_item, return_errors?: true)

      :ok
    end
  end
end
