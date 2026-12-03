defmodule Easymeals.SyncBringTest do
  use Easymeals.DataCase

  alias Easymeals.BringStub
  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.{BringList, Ingredient}

  setup do
    System.put_env("BRING_EMAIL", "family@example.com")
    System.put_env("BRING_PASSWORD", "secret")
    :ok
  end

  test "sync stores lists, makes the first default and loads the catalog" do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "ica", name: "ICA"}])

    assert :ok = Kitchen.sync_bring()

    assert [%{uuid: "lidl", default: true}, %{uuid: "ica", default: false}] =
             Ash.read!(BringList) |> Enum.sort_by(& &1.name, :desc)

    assert [%Ingredient{key: "Zwiebeln"} = onions] = Ash.read!(Ingredient)
    assert Ingredient.name(onions) == "Onions"
  end

  test "a list deleted in Bring! disappears and its ingredients fall back to the default" do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "ica", name: "ICA"}])
    :ok = Kitchen.sync_bring()

    onions =
      Ash.read_one!(Ingredient)
      |> Ash.Changeset.for_update(:set_store, %{store_list_id: "ica"})
      |> Ash.update!()

    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])
    :ok = Kitchen.sync_bring()

    assert [%{uuid: "lidl"}] = Ash.read!(BringList)
    assert %{store_list_id: nil} = Ash.reload!(onions)
  end

  test "sync fails without credentials" do
    System.delete_env("BRING_PASSWORD")
    assert {:error, _} = Kitchen.sync_bring()
  end
end
