defmodule DinnerPlans.Kitchen.SyncBring do
  @moduledoc "Mirrors the account's Bring! lists and the en-GB catalog into the database."
  use Ash.Resource.Actions.Implementation

  require Ash.Query
  alias DinnerPlans.Accounts
  alias DinnerPlans.Bring.Client
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.{BringList, Ingredient}

  @locale "en-GB"

  @impl true
  def run(_input, _opts, context) do
    opts = Ash.Context.to_opts(context)

    with {:ok, session} <- Accounts.bring_session(context.tenant),
         {:ok, lists} <- Client.lists(session),
         {:ok, catalog} <- Client.catalog(@locale) do
      Ash.bulk_create!(lists, BringList, :upsert, [return_errors?: true] ++ opts)

      uuids = Enum.map(lists, & &1.uuid)

      # Ingredients on a removed list fall back to the default (the FK nilifies).
      BringList
      |> Ash.Query.filter(uuid not in ^uuids)
      |> Ash.bulk_destroy!(:destroy, %{}, opts)

      unless Kitchen.default_bring_list!(opts) do
        if first = List.first(lists),
          do: first.uuid |> Kitchen.get_bring_list!(opts) |> Kitchen.make_default_list!(opts)
      end

      catalog
      |> Enum.uniq_by(& &1.key)
      |> Enum.map(&%{key: &1.key, names: %{@locale => &1.name}})
      |> Ash.bulk_create!(Ingredient, :import_catalog_item, [return_errors?: true] ++ opts)

      :ok
    end
  end
end
