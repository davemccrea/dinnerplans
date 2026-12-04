defmodule DinnerPlansWeb.StaplesLiveTest do
  use DinnerPlansWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias DinnerPlans.BringStub
  alias DinnerPlans.Kitchen

  setup :sign_in

  setup %{account: account} do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "asian", name: "Asian shop"}])
    :ok = Kitchen.sync_bring(scope: account)
  end

  test "staples can be added, moved to a shop and removed", %{account: account, conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/staples")
    assert has_element?(view, "#no-staples")

    view |> form("#add-staple", %{name: "onions"}) |> render_submit()
    assert_push_event view, "reset-form", %{id: "add-staple"}
    view |> form("#add-staple", %{name: "Tofu"}) |> render_submit()
    view |> form("#add-staple", %{name: "Milk"}) |> render_submit()

    onions = Kitchen.find_ingredient_by_name!("Onions", scope: account)
    tofu = Kitchen.find_ingredient_by_name!("Tofu", scope: account)
    milk = Kitchen.find_ingredient_by_name!("Milk", scope: account)
    asian = Kitchen.get_bring_list!("asian", scope: account)
    assert has_element?(view, "#staple-#{onions.id}", "Onions")

    view
    |> element("#store-form-#{tofu.id}")
    |> render_change(%{"ingredient" => tofu.id, "store" => asian.id})

    view |> element("#remove-staple-#{milk.id}") |> render_click()
    refute has_element?(view, "#staple-#{milk.id}")
    assert Kitchen.get_ingredient!(tofu.id, scope: account).store_list_id == asian.id
  end

  test "pantry items are added and removed, and are never staples too", %{
    account: account,
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/staples")
    assert has_element?(view, "#no-pantry")

    view |> form("#add-staple", %{name: "onions"}) |> render_submit()
    onions = Kitchen.find_ingredient_by_name!("Onions", scope: account)
    assert has_element?(view, "#staple-#{onions.id}")

    # Marking it pantry takes it off the staples.
    view |> form("#add-pantry", %{name: "Onions"}) |> render_submit()
    assert_push_event view, "reset-form", %{id: "add-pantry"}
    assert has_element?(view, "#pantry-#{onions.id}", "Onions")
    refute has_element?(view, "#staple-#{onions.id}")

    view |> form("#add-staple", %{name: "Onions"}) |> render_submit()
    refute has_element?(view, "#pantry-#{onions.id}")

    view |> form("#add-pantry", %{name: "Flour"}) |> render_submit()
    flour = Kitchen.find_ingredient_by_name!("Flour", scope: account)
    view |> element("#remove-pantry-#{flour.id}") |> render_click()
    refute has_element?(view, "#pantry-#{flour.id}")
    refute Kitchen.get_ingredient!(flour.id, scope: account).pantry
  end

  test "the add boxes suggest known ingredients as you type", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/staples")
    view |> form("#add-staple", %{name: "Onions"}) |> render_submit()

    view |> form("#add-pantry", %{name: "oni"}) |> render_change()
    assert has_element?(view, "#pantry-suggestions [data-suggestion='Onions']")
    refute has_element?(view, "#staple-suggestions")

    view |> form("#add-pantry", %{name: "Onions"}) |> render_submit()
    refute has_element?(view, "#pantry-suggestions")
  end
end
