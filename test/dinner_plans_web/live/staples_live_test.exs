defmodule DinnerPlansWeb.StaplesLiveTest do
  use DinnerPlansWeb.ConnCase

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
end
