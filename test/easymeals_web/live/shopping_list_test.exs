defmodule EasymealsWeb.ShoppingListTest do
  use EasymealsWeb.ConnCase

  import Phoenix.LiveViewTest
  require Ash.Query
  alias Easymeals.BringStub
  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.Ingredient

  setup do
    System.put_env("BRING_EMAIL", "family@example.com")
    System.put_env("BRING_PASSWORD", "secret")
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "asian", name: "Asian shop"}])
    :ok = Kitchen.sync_bring()

    soup =
      Kitchen.create_meal!(%{
        title: "Soup",
        meal_ingredients: [%{ingredient_name: "Onions", amount: "1"}]
      })

    bibimbap =
      Kitchen.create_meal!(%{
        title: "Bibimbap",
        meal_ingredients: [
          %{ingredient_name: "Onions", amount: "2"},
          %{ingredient_name: "Gochujang"}
        ]
      })

    Kitchen.plan_day!(~D[2026-11-30], soup.id)
    Kitchen.plan_day!(~D[2026-12-01], bibimbap.id)
    # Next week's meals aren't on this week's list.
    Kitchen.plan_day!(~D[2026-12-07], soup.id)

    %{gochujang: Ash.read_one!(Ash.Query.filter(Ingredient, custom_name == "Gochujang"))}
  end

  test "merges the week's ingredients by store and sends them to Bring!", %{
    conn: conn,
    gochujang: gochujang
  } do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    assert has_element?(view, "#store-lidl #item-#{gochujang.id}")
    assert has_element?(view, "#store-lidl li", "1 + 2")

    view
    |> element("#store-form-#{gochujang.id}")
    |> render_change(%{"ingredient" => gochujang.id, "store" => "asian"})

    assert has_element?(view, "#store-asian #item-#{gochujang.id}")
    assert Kitchen.get_ingredient!(gochujang.id).store_list_id == "asian"

    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "asian",
                     %{"changes" => [%{"itemId" => "Gochujang", "spec" => ""}]}}

    assert_received {:bring_saved, "lidl",
                     %{"changes" => [%{"itemId" => "Zwiebeln", "spec" => "1 + 2"}]}}

    refute has_element?(view, "#send-failed")
  end

  test "unticked days and ingredients stay off the Bring! list", %{
    conn: conn,
    gochujang: gochujang
  } do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#shop-day-2026-11-30") |> render_click()
    assert has_element?(view, "#store-lidl li", "2")
    refute has_element?(view, "#store-lidl li", "1 + 2")

    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "lidl",
                     %{"changes" => [%{"itemId" => "Zwiebeln", "spec" => "2"}]}}
  end

  test "a failed send shows the error and the list as text", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    System.delete_env("BRING_PASSWORD")

    view |> element("#send-to-bring") |> render_click()

    assert has_element?(view, "#send-failed", "BRING_PASSWORD is not set")
    assert has_element?(view, "#shopping-text", "Onions – 1 + 2")
  end
end
