defmodule DinnerPlans.Kitchen.SyncBring do
  @moduledoc """
  Mirrors the household's Bring! lists, the catalog in every language the
  app offers, and each member's name and photo, into the database. Only lists every signed-in member has are
  kept, so Send works whoever presses it.
  """
  use Ash.Resource.Actions.Implementation

  require Ash.Query
  alias DinnerPlans.Accounts
  alias DinnerPlans.Bring.Client
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.BringList
  alias DinnerPlans.Kitchen.Ingredient

  @locales ["en-GB", "sv-SE"]

  @impl true
  def run(_input, _opts, context) do
    opts = Ash.Context.to_opts(context)

    with {:ok, lists} <- shared_lists(context.tenant),
         {:ok, catalogs} <- fetch_catalogs() do
      Ash.bulk_create!(lists, BringList, :upsert, [return_errors?: true] ++ opts)

      uuids = Enum.map(lists, & &1.uuid)

      # Ingredients on a removed list fall back to the default (the FK nilifies).
      BringList
      |> Ash.Query.filter(uuid not in ^uuids)
      |> Ash.bulk_destroy!(:destroy, %{}, opts)

      first = List.first(lists)

      if first && !Kitchen.default_bring_list!(opts),
        do: first.uuid |> Kitchen.get_bring_list!(opts) |> Kitchen.make_default_list!(opts)

      # Every language's name at once, so switching language needs no sync.
      for({locale, catalog} <- catalogs, item <- catalog, do: {locale, item})
      |> Enum.group_by(fn {_locale, item} -> item.key end)
      |> Enum.map(fn {key, [{_, first} | _] = items} ->
        %{
          key: key,
          names: Map.new(items, fn {locale, item} -> {locale, item.name} end),
          section_names: Map.new(items, fn {locale, item} -> {locale, item.section} end),
          section_key: first.section_key,
          section_position: first.section_position
        }
      end)
      |> Ash.bulk_create!(Ingredient, :import_catalog_item, [return_errors?: true] ++ opts)

      Kitchen.fold_customs_into_catalog!(opts)
    end
  end

  defp shared_lists(household_id) do
    lists =
      household_id
      |> Accounts.list_signed_in_members!()
      |> Enum.reduce_while(:none, &add_member_lists/2)

    case lists do
      :none -> {:error, "Nobody in the household is signed in to Bring!"}
      {:error, _} = error -> error
      lists -> {:ok, lists}
    end
  end

  defp add_member_lists(account, acc) do
    with {:ok, session} <- Accounts.bring_session(account.id),
         {:ok, lists} <- Client.lists(session) do
      refresh_profile(account, session)
      {:cont, if(acc == :none, do: lists, else: shared(acc, lists))}
    else
      error -> {:halt, error}
    end
  end

  # A profile Bring! doesn't serve this time keeps the last one rather than failing the sync.
  defp refresh_profile(account, session) do
    with {:ok, profile} <- Client.profile(session) do
      Accounts.set_account_profile!(account, Map.take(profile, [:name, :photo_url]))
    end
  end

  defp shared(lists, others) do
    uuids = MapSet.new(others, & &1.uuid)
    Enum.filter(lists, &(&1.uuid in uuids))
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
