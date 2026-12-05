defmodule DinnerPlansWeb.ShoppingListTest do
  use DinnerPlansWeb.ConnCase, async: false

  require Ash.Query
  import Phoenix.LiveViewTest
  alias DinnerPlans.BringStub
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.Ingredient

  setup :sign_in

  setup %{account: account} do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "asian", name: "Asian shop"}])
    :ok = Kitchen.sync_bring(scope: account)

    soup =
      Kitchen.create_meal!(
        %{
          title: "Soup",
          meal_ingredients: [%{ingredient_name: "Onions", details: "1"}]
        },
        scope: account
      )

    bibimbap =
      Kitchen.create_meal!(
        %{
          title: "Bibimbap",
          meal_ingredients: [
            %{ingredient_name: "Onions", details: "2"},
            # Headings group a meal's rows; they never reach the list.
            %{heading: "Sauce"},
            # Details go to Bring! as written.
            %{ingredient_name: "Gochujang", details: "1 burk"}
          ]
        },
        scope: account
      )

    Kitchen.plan_day!(~D[2026-11-30], soup.id, scope: account)
    Kitchen.plan_day!(~D[2026-12-01], bibimbap.id, scope: account)
    # Next week's meals aren't on this week's list.
    Kitchen.plan_day!(~D[2026-12-07], soup.id, scope: account)

    %{
      gochujang:
        Ash.read_one!(Ash.Query.filter(Ingredient, custom_name == "Gochujang"),
          tenant: account.household_id
        )
    }
  end

  defp open_shop(conn) do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    view |> element("#shop-tab") |> render_click()
    view
  end

  test "left-off items wait unticked at the end of their shop, sent only once ticked", %{
    conn: conn,
    gochujang: gochujang
  } do
    view = open_shop(conn)
    view |> element("#leave_off-#{gochujang.id}") |> render_click()

    assert has_element?(view, "#item-#{gochujang.id} .badge", "at home")
    assert has_element?(view, "#shop-item-#{gochujang.id}:not([checked])")
    assert view |> element("#store-lidl") |> render() =~ ~r/Onions.*Gochujang/s

    # Running low: a tick puts it back on; this time it's there.
    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    assert has_element?(view, "#shop-item-#{gochujang.id}[checked]")
    view |> element("#shop-item-#{gochujang.id}") |> render_click()

    view |> element("#send-to-bring") |> render_click()
    assert_received {:bring_saved, "lidl", %{"changes" => [%{"itemId" => "Zwiebeln"}]}}
  end

  test "each shop's items follow Bring!'s sections, custom ones last under Other", %{
    account: account,
    conn: conn
  } do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}], [
      %{key: "Zwiebeln", name: "Onions", sv: "Lök"},
      %{key: "Milch", name: "Milk", section: "Milk & Cheese"}
    ])

    :ok = Kitchen.sync_bring(scope: account)

    milk =
      Kitchen.create_meal!(%{title: "Pancakes", meal_ingredients: [%{ingredient_name: "Milk"}]},
        scope: account
      )

    Kitchen.plan_day!(~D[2026-12-02], milk.id, scope: account)

    assert view_shop(conn) =~
             ~r/Fruits &amp; Vegetables.*Onions.*Milk &amp; Cheese.*Milk.*Other.*Gochujang/s
  end

  defp view_shop(conn), do: conn |> open_shop() |> element("#store-lidl") |> render()

  test "a custom item's chosen section sorts it here and, with its icon, goes to Bring!", %{
    account: account,
    conn: conn,
    gochujang: gochujang
  } do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}], [
      %{key: "Zwiebeln", name: "Onions", sv: "Lök"},
      %{key: "Milch", name: "Milk", section: "Milk & Cheese"}
    ])

    :ok = Kitchen.sync_bring(scope: account)
    Kitchen.customize_ingredient!(gochujang, "Milch", "Milk & Cheese", scope: account)

    view = open_shop(conn)
    assert view |> element("#store-lidl") |> render() =~ ~r/Milk &amp; Cheese.*Gochujang/s

    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_details,
                     %{
                       "listUuid" => "lidl",
                       "itemId" => "Gochujang",
                       "userIconItemId" => "Milch",
                       "userSectionId" => "Milk & Cheese"
                     }}

    # Catalog items keep Bring!'s own look.
    refute_received {:bring_details, %{"itemId" => "Zwiebeln"}}
  end

  test "a ticked left-off item is sent like any other", %{conn: conn, gochujang: gochujang} do
    view = open_shop(conn)
    view |> element("#leave_off-#{gochujang.id}") |> render_click()
    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "lidl", %{"changes" => changes}}
    assert Enum.map(changes, & &1["itemId"]) |> Enum.sort() == ["Gochujang", "Zwiebeln"]
  end

  test "merges the week's ingredients by store, sends them and remembers the send", %{
    account: account,
    conn: conn,
    gochujang: gochujang
  } do
    view = open_shop(conn)

    assert has_element?(view, "#store-lidl #item-#{gochujang.id}")
    assert has_element?(view, "#store-lidl li", "1 + 2")

    view |> element("#move-#{gochujang.id}-asian") |> render_click()

    assert has_element?(view, "#store-asian #item-#{gochujang.id}")

    assert Kitchen.get_ingredient!(gochujang.id, scope: account).store_list_id ==
             Kitchen.get_bring_list!("asian", scope: account).id

    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "asian",
                     %{"changes" => [%{"itemId" => "Gochujang", "spec" => "1 burk"}]}}

    assert_received {:bring_saved, "lidl",
                     %{"changes" => [%{"itemId" => "Zwiebeln", "spec" => "1 + 2"}]}}

    refute has_element?(view, "#send-failed")
    assert has_element?(view, "#sent", "Sent 2 items")

    # The checks pop in just once: the next click settles them.
    assert has_element?(view, "#item-#{gochujang.id} .sent-pop")
    view |> element("[phx-click*=toggle_planned]", "Soup") |> render_click()
    refute has_element?(view, ".sent-pop")
    view |> element("[phx-click*=toggle_planned]", "Soup") |> render_click()

    # Still sent after a reload, with nothing new to send.
    view = open_shop(conn)
    assert has_element?(view, "#sent", "Sent 2 items")
    refute has_element?(view, "#send-to-bring")
  end

  test "after a send, only new or changed items go out again", %{account: account, conn: conn} do
    view = open_shop(conn)
    view |> element("#send-to-bring") |> render_click()
    assert_received {:bring_saved, "lidl", _}

    stew =
      Kitchen.create_meal!(
        %{
          title: "Stew",
          meal_ingredients: [
            %{ingredient_name: "Onions", details: "3"},
            %{ingredient_name: "Leeks"}
          ]
        },
        scope: account
      )

    Kitchen.plan_day!(~D[2026-12-02], stew.id, scope: account)

    view = open_shop(conn)
    assert has_element?(view, "#send-to-bring", "Send 2 new items")
    view |> element("#send-to-bring") |> render_click()

    # Onions' details changed and Leeks are new; Gochujang isn't sent again.
    assert_received {:bring_saved, "lidl", %{"changes" => changes}}

    assert Enum.map(changes, &{&1["itemId"], &1["spec"]}) == [
             {"Zwiebeln", "1 + 2 + 3"},
             {"Leeks", ""}
           ]

    assert has_element?(view, "#sent", "Sent 4 items")
  end

  test "items left off a send don't come back as new", %{
    account: account,
    conn: conn,
    gochujang: gochujang
  } do
    view = open_shop(conn)
    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    view |> element("#send-to-bring") |> render_click()

    view = open_shop(conn)
    assert has_element?(view, "#sent")

    # Onions went to Bring!; Gochujang was left off, so it keeps its checkbox.
    onions = Kitchen.find_ingredient_by_name!("Onions", scope: account)
    assert has_element?(view, "#item-#{onions.id}", "sent")
    refute has_element?(view, "#shop-item-#{onions.id}")
    refute has_element?(view, "#item-#{onions.id} .dropdown")
    refute has_element?(view, "#item-#{gochujang.id}", "sent")
    assert has_element?(view, "#shop-item-#{gochujang.id}")
  end

  test "what's ticked survives leaving the page", %{conn: conn, gochujang: gochujang} do
    view = open_shop(conn)
    view |> element("[phx-click*=toggle_planned]", "Soup") |> render_click()
    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    assert has_element?(view, "#send-to-bring", "Send 1 item")

    view = open_shop(conn)
    assert has_element?(view, "#send-to-bring", "Send 1 item")
    refute has_element?(view, "#store-lidl li", "1 + 2")
  end

  test "unticked days and ingredients stay off the Bring! list", %{
    account: account,
    conn: conn,
    gochujang: gochujang
  } do
    view = open_shop(conn)

    view |> element("[phx-click*=toggle_planned]", "Soup") |> render_click()
    assert has_element?(view, "#store-lidl li", "2")
    refute has_element?(view, "#store-lidl li", "1 + 2")

    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "lidl",
                     %{"changes" => [%{"itemId" => "Zwiebeln", "spec" => "2"}]}}

    assert Kitchen.get_sent_week!(~D[2026-11-30], scope: account).item_count == 1

    # Ticking them back on makes them sendable again.
    view |> element("[phx-click*=toggle_planned]", "Soup") |> render_click()
    view |> element("#shop-item-#{gochujang.id}") |> render_click()
    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "lidl",
                     %{
                       "changes" => [
                         %{"itemId" => "Zwiebeln", "spec" => "1 + 2"},
                         %{"itemId" => "Gochujang", "spec" => "1 burk"}
                       ]
                     }}

    assert Kitchen.get_sent_week!(~D[2026-11-30], scope: account).item_count == 3
  end

  test "always-add items are left out until chosen, then go out with the week once each", %{
    account: account,
    conn: conn
  } do
    Kitchen.mark_always_add!("Onions", scope: account)
    tofu = Kitchen.mark_always_add!("Tofu", scope: account)

    Kitchen.set_ingredient_store!(tofu, Kitchen.get_bring_list!("asian", scope: account).id,
      scope: account
    )

    view = open_shop(conn)
    view |> element("#shop-always-add") |> render_click()

    # Onions are already in a dinner, so they show once, with the dinner's details.
    assert has_element?(view, "#store-asian #item-#{tofu.id}", "always add")
    assert has_element?(view, "#store-lidl li", "1 + 2")

    view |> element("#send-to-bring") |> render_click()
    assert_received {:bring_saved, "asian", %{"changes" => [%{"itemId" => "Tofu"}]}}
    assert_received {:bring_saved, "lidl", %{"changes" => changes}}
    assert length(changes) == 2

    view |> element("#shop-always-add") |> render_click()
    refute has_element?(view, "#item-#{tofu.id}")
  end

  test "an always-add item already on its Bring! list keeps the details it has there", %{
    account: account,
    conn: conn
  } do
    Kitchen.mark_always_add!("Milk", scope: account)
    Kitchen.mark_always_add!("Tofu", scope: account)
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}], [], %{"lidl" => ["Milk"]})

    view = open_shop(conn)
    view |> element("#shop-always-add") |> render_click()
    view |> element("#send-to-bring") |> render_click()

    assert_received {:bring_saved, "lidl", %{"changes" => changes}}
    ids = Enum.map(changes, & &1["itemId"])
    assert "Tofu" in ids
    refute "Milk" in ids
  end

  test "a failed send shows the error and the list as text", %{account: account, conn: conn} do
    view = open_shop(conn)
    # Bring! stops accepting the account's refresh token.
    DinnerPlans.Accounts.upsert_account!(%{
      bring_uuid: "user-1",
      email: account.email,
      refresh_token: "revoked",
      household_id: account.household_id
    })

    view |> element("#send-to-bring") |> render_click()

    assert has_element?(view, "#send-failed", "sign in again")
    assert has_element?(view, "#shopping-text", "Onions – 1 + 2")
    refute Kitchen.get_sent_week!(~D[2026-11-30], scope: account)
  end

  test "a store failing mid-send names the store, and the week isn't remembered as sent", %{
    account: account,
    conn: conn,
    gochujang: gochujang
  } do
    view = open_shop(conn)
    view |> element("#move-#{gochujang.id}-asian") |> render_click()

    BringStub.stub([
      %{uuid: "lidl", name: "Lidl", fail: true},
      %{uuid: "asian", name: "Asian shop"}
    ])

    view |> element("#send-to-bring") |> render_click()

    # The Asian shop went first and got its items; Lidl failed.
    assert_received {:bring_saved, "asian", _}
    assert has_element?(view, "#send-failed", "Lidl: Bring! answered 500")
    refute Kitchen.get_sent_week!(~D[2026-11-30], scope: account)
  end

  test "a list that can't be read while checking always-add items stops the send before saving",
       %{
         account: account,
         conn: conn
       } do
    Kitchen.mark_always_add!("Tofu", scope: account)
    view = open_shop(conn)
    view |> element("#shop-always-add") |> render_click()
    BringStub.stub([%{uuid: "lidl", name: "Lidl", fail: true}])

    view |> element("#send-to-bring") |> render_click()

    assert has_element?(view, "#send-failed", "Lidl: Bring! answered 500")
    refute_received {:bring_saved, _, _}
  end
end
