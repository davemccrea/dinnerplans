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
  alias DinnerPlans.Repo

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

      fold_customs_into_catalog(context.tenant)
      :ok
    end
  end

  # A custom ingredient named like a catalog item (typed or seeded before the catalog was
  # synced) would never change language: point its rows at the catalog item instead. The
  # catalog item takes the custom one's list rules and store only if it has none of them.
  defp fold_customs_into_catalog(household_id) do
    %{rows: rows} =
      Repo.query!(
        """
        SELECT DISTINCT ON (c.id) c.id, k.id
        FROM ingredients c
        JOIN ingredients k ON k.account_id = c.account_id AND k.key IS NOT NULL
          AND EXISTS (SELECT 1 FROM jsonb_each_text(k.names) WHERE lower(value) = lower(c.custom_name))
        WHERE c.account_id = $1 AND c.key IS NULL
        ORDER BY c.id, k.key
        """,
        [Ecto.UUID.dump!(household_id)]
      )

    if rows != [] do
      folds = """
      unnest($1::uuid[], $2::uuid[]) AS f(custom_id, catalog_id)
      """

      args = Enum.zip_with(rows, & &1)

      {:ok, _} =
        Repo.transaction(fn ->
          Repo.query!(
            "UPDATE meal_ingredients m SET ingredient_id = f.catalog_id FROM #{folds} WHERE m.ingredient_id = f.custom_id",
            args
          )

          Repo.query!(
            """
            UPDATE ingredients k
            SET always_add = c.always_add, leave_off = c.leave_off, store_list_id = c.store_list_id
            FROM (
              SELECT DISTINCT ON (f.catalog_id) f.catalog_id, c.always_add, c.leave_off, c.store_list_id
              FROM #{folds} JOIN ingredients c ON c.id = f.custom_id
              ORDER BY f.catalog_id, c.always_add DESC, c.leave_off DESC, c.store_list_id NULLS LAST
            ) c
            WHERE k.id = c.catalog_id AND NOT k.always_add AND NOT k.leave_off AND k.store_list_id IS NULL
            """,
            args
          )

          Repo.query!("DELETE FROM ingredients WHERE id = ANY($1)", [hd(args)])
        end)
    end

    :ok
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
