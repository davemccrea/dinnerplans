defmodule DinnerPlans.SyncBringTest do
  use DinnerPlans.DataCase, async: false

  alias DinnerPlans.BringStub
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.BringList
  alias DinnerPlans.Kitchen.Ingredient

  setup do
    %{account: account_fixture()}
  end

  test "sync stores lists, makes the first default and loads the catalog", %{account: account} do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "ica", name: "ICA"}])

    assert :ok = Kitchen.sync_bring(scope: account)

    assert [%{uuid: "lidl", default: true}, %{uuid: "ica", default: false}] =
             Ash.read!(BringList, tenant: account.household_id) |> Enum.sort_by(& &1.name, :desc)

    assert [%Ingredient{key: "Zwiebeln", name: "Onions"}] =
             Kitchen.list_ingredients!(load: :name, scope: account)
  end

  test "the catalog is in English and Swedish, and names follow the account's language", %{
    account: account
  } do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])
    :ok = Kitchen.sync_bring(scope: account)

    assert [
             %Ingredient{
               names: %{"en-GB" => "Onions", "sv-SE" => "Lök"},
               section_names: %{"en-GB" => "Fruits & Vegetables", "sv-SE" => "Frukt & grönt"},
               section_position: 0
             }
           ] = Kitchen.list_ingredients!(scope: account)

    account = DinnerPlans.Accounts.set_account_locale!(account, "sv-SE")

    assert [%Ingredient{name: "Lök", section_name: "Frukt & grönt"}] =
             Kitchen.list_ingredients!(load: [:name, :section_name], scope: account)

    assert %Ingredient{key: "Zwiebeln"} = Kitchen.find_ingredient_by_name!("lök", scope: account)
    # Either language finds it.
    assert %Ingredient{key: "Zwiebeln"} =
             Kitchen.find_ingredient_by_name!("onions", scope: account)
  end

  test "a custom ingredient named like a catalog item becomes it, so it changes language", %{
    account: account
  } do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])
    # Typed before the catalog was synced, so it was made custom.
    onions = Kitchen.create_custom_ingredient!("onions", scope: account)
    Kitchen.set_always_add!(onions, true, scope: account)

    meal =
      Kitchen.create_meal!(%{title: "Soup", meal_ingredients: [%{ingredient_name: "onions"}]},
        scope: account
      )

    :ok = Kitchen.sync_bring(scope: account)

    account = DinnerPlans.Accounts.set_account_locale!(account, "sv-SE")

    assert [%Ingredient{key: "Zwiebeln", name: "Lök", always_add: true}] =
             Kitchen.list_ingredients!(load: :name, scope: account)

    assert %{meal_ingredients: [%{ingredient_name: "Lök"}]} =
             Kitchen.get_meal!(meal.id,
               load: [meal_ingredients: :ingredient_name],
               scope: account
             )
  end

  test "folding keeps a catalog item's own list rules, else takes the custom one's", %{
    account: account
  } do
    catalog = fn key, names ->
      Ash.create!(Ingredient, %{key: key, names: names},
        action: :import_catalog_item,
        tenant: account.household_id
      )
    end

    catalog.("Zwiebeln", %{"en-GB" => "Onions", "sv-SE" => "Lök"})
    leeks = catalog.("Lauch", %{"en-GB" => "Leeks"})
    Kitchen.set_always_add!(leeks, true, scope: account)

    # Typed in Swedish before the sync, and at home.
    lok = Kitchen.create_custom_ingredient!("lök", scope: account)
    Kitchen.set_leave_off!(lok, true, scope: account)
    leek = Kitchen.create_custom_ingredient!("LEEKS", scope: account)
    Kitchen.set_leave_off!(leek, true, scope: account)

    meal =
      Kitchen.create_meal!(%{title: "Soup", meal_ingredients: [%{ingredient_name: "lök"}]},
        scope: account
      )

    :ok = Kitchen.fold_customs_into_catalog!(scope: account)

    assert [
             %{key: "Lauch", always_add: true, leave_off: false},
             %{key: "Zwiebeln", leave_off: true}
           ] = Kitchen.list_ingredients!(query: [sort: :key], scope: account)

    assert %{meal_ingredients: [%{ingredient: %{key: "Zwiebeln"}}]} =
             Kitchen.get_meal!(meal.id, load: [meal_ingredients: :ingredient], scope: account)
  end

  test "a list deleted in Bring! disappears and its ingredients fall back to the default", %{
    account: account
  } do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "ica", name: "ICA"}])
    :ok = Kitchen.sync_bring(scope: account)

    ica = Kitchen.get_bring_list!("ica", scope: account)
    onions = Kitchen.list_ingredients!(scope: account) |> hd()
    onions = Kitchen.set_ingredient_store!(onions, ica.id, scope: account)

    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])
    :ok = Kitchen.sync_bring(scope: account)

    assert [%{uuid: "lidl"}] = Ash.read!(BringList, tenant: account.household_id)
    assert %{store_list_id: nil} = Ash.reload!(onions, tenant: account.household_id)
  end

  test "two accounts sharing a Bring! list each keep their own copy and catalog", %{
    account: account
  } do
    other = account_fixture(%{bring_uuid: "user-2", email: "friend@example.com"})
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])

    :ok = Kitchen.sync_bring(scope: account)
    :ok = Kitchen.sync_bring(scope: other)

    for scope <- [account, other] do
      assert [%{uuid: "lidl", default: true}] = Kitchen.list_bring_lists!(scope: scope)
      assert [_onions] = Kitchen.list_ingredients!(scope: scope)
    end
  end

  test "the daily job syncs every signed-in account", %{account: account} do
    other = account_fixture(%{bring_uuid: "user-2", email: "friend@example.com"})
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])

    Kitchen.BringList.AshOban.ActionWorker.DailySync.new(%{}) |> Oban.insert!()
    assert %{success: 3, failure: 0} = Oban.drain_queue(queue: :default, with_recursion: true)

    for scope <- [account, other] do
      assert [%{uuid: "lidl"}] = Kitchen.list_bring_lists!(scope: scope)
    end
  end

  test "a household keeps only the lists every member has in Bring!", %{account: account} do
    partner =
      account_fixture(%{
        bring_uuid: "user-2",
        email: "partner@example.com",
        household_id: account.household_id
      })

    BringStub.stub(%{
      "user-1" => [%{uuid: "lidl", name: "Lidl"}, %{uuid: "mine", name: "Mine"}],
      "user-2" => [%{uuid: "lidl", name: "Lidl"}, %{uuid: "theirs", name: "Theirs"}]
    })

    assert :ok = Kitchen.sync_bring(scope: partner)
    assert [%{uuid: "lidl"}] = Kitchen.list_bring_lists!(scope: account)
  end

  test "sync picks up each member's current name and photo from Bring!", %{account: account} do
    partner =
      account_fixture(%{
        bring_uuid: "user-2",
        email: "partner@example.com",
        household_id: account.household_id,
        name: "Old name",
        photo: "old-photo"
      })

    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])
    :ok = Kitchen.sync_bring(scope: account)

    assert %{name: "Sam", photo_hash: hash} = Ash.reload!(account)

    assert %{photo: "photo-1-bytes"} =
             DinnerPlans.Accounts.get_account_photo!(account.id, account.household_id)

    assert hash
    # user-2 has since removed their name and photo in Bring!.
    assert %{name: nil, photo_hash: nil} = Ash.reload!(partner)
  end

  test "a refresh token Bring! rejects signs the account out", %{account: account} do
    BringStub.stub([])

    account =
      DinnerPlans.Accounts.upsert_account!(%{
        bring_uuid: "user-1",
        email: account.email,
        refresh_token: "revoked",
        household_id: account.household_id
      })

    assert {:error, error} = Kitchen.sync_bring(scope: account)
    assert Exception.message(error) =~ "sign in again"
    refute DinnerPlans.Accounts.get_signed_in_account!(account.id)
  end

  test "the refresh token is stored encrypted", %{account: account} do
    {:ok, %{rows: [[stored]]}} =
      Repo.query("SELECT refresh_token FROM accounts WHERE id = $1", [Ecto.UUID.dump!(account.id)])

    refute stored =~ "refresh"
    assert DinnerPlans.Accounts.get_signed_in_account!(account.id).refresh_token == "refresh"
  end
end
