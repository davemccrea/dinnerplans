defmodule DinnerPlansWeb.ListRulesLiveTest do
  use DinnerPlansWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias DinnerPlans.BringStub
  alias DinnerPlans.Kitchen

  setup :sign_in

  setup %{account: account} do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "asian", name: "Asian shop"}])
    :ok = Kitchen.sync_bring(scope: account)
  end

  test "always-add items can be added, moved to a shop and removed", %{
    account: account,
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/list-rules")
    assert has_element?(view, "#no-always_add")

    view |> form("#add-always_add", %{name: "onions"}) |> render_submit()
    assert_push_event view, "reset-form", %{id: "add-always_add"}
    view |> form("#add-always_add", %{name: "Tofu"}) |> render_submit()
    view |> form("#add-always_add", %{name: "Milk"}) |> render_submit()

    onions = Kitchen.find_ingredient_by_name!("Onions", scope: account)
    tofu = Kitchen.find_ingredient_by_name!("Tofu", scope: account)
    milk = Kitchen.find_ingredient_by_name!("Milk", scope: account)
    asian = Kitchen.get_bring_list!("asian", scope: account)
    assert has_element?(view, "#always_add-#{onions.id}", "Onions")

    view
    |> element("#store-form-#{tofu.id}")
    |> render_change(%{"ingredient" => tofu.id, "store" => asian.id})

    view |> element("#remove-always_add-#{milk.id}") |> render_click()
    refute has_element?(view, "#always_add-#{milk.id}")
    assert Kitchen.get_ingredient!(tofu.id, scope: account).store_list_id == asian.id
  end

  test "left-off items are added and removed, and are never always added too", %{
    account: account,
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/list-rules")
    assert has_element?(view, "#no-leave_off")

    view |> form("#add-always_add", %{name: "onions"}) |> render_submit()
    onions = Kitchen.find_ingredient_by_name!("Onions", scope: account)
    assert has_element?(view, "#always_add-#{onions.id}")

    # Leaving it off takes it off always add.
    view |> form("#add-leave_off", %{name: "Onions"}) |> render_submit()
    assert_push_event view, "reset-form", %{id: "add-leave_off"}
    assert has_element?(view, "#leave_off-#{onions.id}", "Onions")
    refute has_element?(view, "#always_add-#{onions.id}")

    view |> form("#add-always_add", %{name: "Onions"}) |> render_submit()
    refute has_element?(view, "#leave_off-#{onions.id}")

    view |> form("#add-leave_off", %{name: "Flour"}) |> render_submit()
    flour = Kitchen.find_ingredient_by_name!("Flour", scope: account)
    view |> element("#remove-leave_off-#{flour.id}") |> render_click()
    refute has_element?(view, "#leave_off-#{flour.id}")
    refute Kitchen.get_ingredient!(flour.id, scope: account).leave_off
  end

  test "the add boxes suggest known ingredients as you type", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/list-rules")
    view |> form("#add-always_add", %{name: "Onions"}) |> render_submit()

    view |> form("#add-leave_off", %{name: "oni"}) |> render_change()
    assert has_element?(view, "#leave_off-suggestions [data-suggestion='Onions']")
    refute has_element?(view, "#always_add-suggestions")

    view |> form("#add-leave_off", %{name: "Onions"}) |> render_submit()
    refute has_element?(view, "#leave_off-suggestions")
  end
end
