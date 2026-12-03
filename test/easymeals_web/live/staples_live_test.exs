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

  test "staples can be added, moved to a shop, removed and sent to Bring!", %{conn: conn} do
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

    view |> element("#send-staples") |> render_click()

    assert_received {:bring_saved, "lidl", %{"changes" => [%{"itemId" => "Zwiebeln"}]}}
    assert_received {:bring_saved, "asian", %{"changes" => [%{"itemId" => "Tofu"}]}}
  end

  test "a staple already on its Bring! list keeps the amount it has there", %{conn: conn} do
    BringStub.stub(
      [%{uuid: "lidl", name: "Lidl"}],
      [%{key: "Zwiebeln", name: "Onions"}],
      %{"lidl" => ["Zwiebeln"]}
    )

    Kitchen.add_staple!("Onions")
    Kitchen.add_staple!("Milk")
    {:ok, view, _html} = live(conn, ~p"/staples")

    view |> element("#send-staples") |> render_click()

    assert_received {:bring_saved, "lidl", %{"changes" => [%{"itemId" => "Milk"}]}}
  end
end
