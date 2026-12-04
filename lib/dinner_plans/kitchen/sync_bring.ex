defmodule DinnerPlans.Kitchen.SyncBring do
  @moduledoc "Mirrors the account's Bring! lists, and the catalog in every language the app offers, into the database."
  use Ash.Resource.Actions.Implementation

  require Ash.Query
  alias DinnerPlans.Accounts
  alias DinnerPlans.Bring.Client
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.{BringList, Ingredient}

  @locales ["en-GB", "sv-SE"]

  @impl true
  def run(_input, _opts, context) do
    opts = Ash.Context.to_opts(context)

    with {:ok, session} <- Accounts.bring_session(context.tenant),
         {:ok, lists} <- Client.lists(session),
         {:ok, catalogs} <- fetch_catalogs() do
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

      # Every language's name at once, so switching language needs no sync.
      for({locale, catalog} <- catalogs, item <- catalog, do: {item.key, {locale, item.name}})
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
      |> Enum.map(fn {key, names} -> %{key: key, names: Map.new(names)} end)
      |> Ash.bulk_create!(Ingredient, :import_catalog_item, [return_errors?: true] ++ opts)

      :ok
    end
  end

  defp fetch_catalogs do
    Enum.reduce_while(@locales, {:ok, []}, fn locale, {:ok, acc} ->
      case Client.catalog(locale) do
        {:ok, catalog} -> {:cont, {:ok, [{locale, catalog} | acc]}}
        error -> {:halt, error}
      end
    end)
  end
end
