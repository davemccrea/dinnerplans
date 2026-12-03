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

  defp open_shop(conn) do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    view |> element("#shop-tab") |> render_click()
    view
  end

  test "merges the week's ingredients by store, sends them and remembers the send", %{
    conn: conn,
    gochujang: gochujang
  } do
    view = open_shop(conn)

    assert has_element?(view, "#store-lidl #item-#{gochujang.id}")
    assert has_element?(view, "#store-lidl li", "1 + 2")

    view |> element("#move-#{gochujang.id}-asian") |> render_click()

    assert has_element?(view, "#store-asian #item-#{gochujang.id}")
    assert Kitchen.get_ingredient!(gochujang.id).store_list_id == "asian"

    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "asian",
                     %{"changes" => [%{"itemId" => "Gochujang", "spec" => ""}]}}

    assert_received {:bring_saved, "lidl",
                     %{"changes" => [%{"itemId" => "Zwiebeln", "spec" => "1 + 2"}]}}

    refute has_element?(view, "#send-failed")
    assert has_element?(view, "#sent", "2 items sent")

    # Still sent after a reload; sending again needs a look at the list first.
    view = open_shop(conn)
    assert has_element?(view, "#sent", "2 items sent")
    refute has_element?(view, "#send-to-bring")
    view |> element("#review-list") |> render_click()
    assert has_element?(view, "#send-to-bring", "Send 2 items again")
  end

  test "unticked days and ingredients stay off the Bring! list", %{
    conn: conn,
    gochujang: gochujang
  } do
    view = open_shop(conn)

    view |> element("#shop-2026-11-30-dinner") |> render_click()
    assert has_element?(view, "#store-lidl li", "2")
    refute has_element?(view, "#store-lidl li", "1 + 2")

    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "lidl",
                     %{"changes" => [%{"itemId" => "Zwiebeln", "spec" => "2"}]}}

    assert Kitchen.get_sent_week!(~D[2026-11-30]).item_count == 1
  end

  test "a lunch's ingredients go on the list and can be left out", %{conn: conn} do
    Kitchen.create_meal!(%{
      title: "Sandwich",
      meal_ingredients: [%{ingredient_name: "Bread"}]
    })
    |> then(&Kitchen.plan_day!(~D[2026-12-02], &1.id, :lunch))

    view = open_shop(conn)
    assert has_element?(view, "#store-lidl li", "Bread")

    view |> element("#shop-2026-12-02-lunch") |> render_click()
    refute has_element?(view, "#store-lidl li", "Bread")
    assert has_element?(view, "#store-lidl li", "1 + 2")
  end

  test "staples go out with the week, once each, and can be left out", %{conn: conn} do
    Kitchen.add_staple!("Onions")
    tofu = Kitchen.add_staple!("Tofu")
    Kitchen.set_ingredient_store!(tofu, "asian")

    view = open_shop(conn)

    # Onions are already in a dinner, so they show once, with the dinner's amounts.
    assert has_element?(view, "#store-asian #item-#{tofu.id}", "staple")
    assert has_element?(view, "#store-lidl li", "1 + 2")

    view |> element("#send-to-bring") |> render_click()
    assert_received {:bring_saved, "asian", %{"changes" => [%{"itemId" => "Tofu"}]}}
    assert_received {:bring_saved, "lidl", %{"changes" => changes}}
    assert length(changes) == 2

    view |> element("#review-list") |> render_click()
    view |> element("#shop-staples") |> render_click()
    refute has_element?(view, "#item-#{tofu.id}")
  end

  test "a staple already on its Bring! list keeps the amount it has there", %{conn: conn} do
    Kitchen.add_staple!("Milk")
    Kitchen.add_staple!("Tofu")
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}], [], %{"lidl" => ["Milk"]})

    view = open_shop(conn)
    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "lidl", %{"changes" => changes}}
    ids = Enum.map(changes, & &1["itemId"])
    assert "Tofu" in ids
    refute "Milk" in ids
  end

  test "a failed send shows the error and the list as text", %{conn: conn} do
    view = open_shop(conn)
    System.delete_env("BRING_PASSWORD")

    view |> element("#send-to-bring") |> render_click()

    assert has_element?(view, "#send-failed", "BRING_PASSWORD is not set")
    assert has_element?(view, "#shopping-text", "Onions – 1 + 2")
    refute Kitchen.get_sent_week!(~D[2026-11-30])
  end
end
