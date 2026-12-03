defmodule EasymealsWeb.StaplesLiveTest do
  use EasymealsWeb.ConnCase

  import Phoenix.LiveViewTest
  alias Easymeals.BringStub
  alias Easymeals.Kitchen

  setup do
    System.put_env("BRING_EMAIL", "family@example.com")
    System.put_env("BRING_PASSWORD", "secret")
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "asian", name: "Asian shop"}])
    :ok = Kitchen.sync_bring()
  end

  test "staples can be added, moved to a shop and removed", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/staples")
    assert has_element?(view, "#no-staples")

    view |> form("#add-staple", %{name: "onions"}) |> render_submit()
    view |> form("#add-staple", %{name: "Tofu"}) |> render_submit()
    view |> form("#add-staple", %{name: "Milk"}) |> render_submit()

    onions = Kitchen.find_ingredient_by_name!("Onions")
    tofu = Kitchen.find_ingredient_by_name!("Tofu")
    milk = Kitchen.find_ingredient_by_name!("Milk")
    assert has_element?(view, "#staple-#{onions.id}", "Onions")

    view
    |> element("#store-form-#{tofu.id}")
    |> render_change(%{"ingredient" => tofu.id, "store" => "asian"})

    view |> element("#remove-staple-#{milk.id}") |> render_click()
    refute has_element?(view, "#staple-#{milk.id}")
    assert Kitchen.get_ingredient!(tofu.id).store_list_id == "asian"
  end
end
