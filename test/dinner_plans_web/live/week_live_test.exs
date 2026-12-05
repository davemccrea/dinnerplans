defmodule DinnerPlansWeb.WeekLiveTest do
  use DinnerPlansWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias DinnerPlans.Kitchen

  setup :sign_in

  setup %{account: account} do
    %{
      soup: Kitchen.create_meal!(%{title: "Soup"}, scope: account),
      tacos:
        Kitchen.create_meal!(%{title: "Tacos", links: ["https://example.com/tacos"]},
          scope: account
        )
    }
  end

  test "shows what the rest of the household plans as they plan it", %{
    account: account,
    conn: conn,
    tacos: tacos
  } do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    Kitchen.plan_day!(~D[2026-12-02], tacos.id, scope: account)
    assert has_element?(view, "#day-2026-12-02", "Tacos")
  end

  test "each step has its own URL, kept across weeks", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    view |> element("#shop-tab") |> render_click()
    assert_patch(view, ~p"/?week=2026-11-30&step=groceries")
    assert has_element?(view, "#shop-step")

    view |> element("a[href='/?week=2026-12-07&step=groceries']") |> render_click()
    assert has_element?(view, "#shop-step")

    view |> element("#plan-tab") |> render_click()
    assert_patch(view, ~p"/?week=2026-12-07")
    assert has_element?(view, "#plan-step")

    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02&step=groceries")
    assert has_element?(view, "#shop-step")
  end

  test "plans a day from a searchable list and keeps it across weeks", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    # A Wednesday opens its Monday-to-Sunday week.
    assert has_element?(view, "#day-2026-11-30")
    assert has_element?(view, "#day-2026-12-06")
    refute has_element?(view, "#day-2026-12-07")

    view |> element("#pick-2026-12-02") |> render_click()
    view |> form("#meal-search", q: "tac") |> render_change()
    refute has_element?(view, "#choices button", "Soup")

    view |> element("#choices button", "Tacos") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Tacos")
    # Choosing clears the search for next time.
    assert has_element?(view, "#choices button", "Soup")

    # Reopening a planned day shows its meal, and ticking another swaps it.
    view |> element("#pick-2026-12-02") |> render_click()
    assert has_element?(view, "#choices button[phx-value-meal] .text-success")
    view |> element("#choices button", "Soup") |> render_click()
    view |> element("#choices button", "Tacos") |> render_click()
    view |> element("#picker-done") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Soup")
    refute has_element?(view, "#day-2026-12-02", "Tacos")

    view |> element("#next-week") |> render_click()
    assert has_element?(view, "#day-2026-12-07")
    view |> element("#previous-week") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Soup")

    view |> element("#clear-2026-12-02") |> render_click()
    refute has_element?(view, "#day-2026-12-02", "Soup")
    refute has_element?(view, "#clear-2026-12-02")
  end

  test "a planned day's picker ticks several meals on and off", %{
    account: account,
    conn: conn,
    soup: soup,
    tacos: tacos
  } do
    Kitchen.plan_day!(~D[2026-12-02], soup.id, scope: account)
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#pick-2026-12-02") |> render_click()
    view |> element("#choices button", "Tacos") |> render_click()
    assert has_element?(view, "#day-2026-12-02 [data-fly-title] span", "Soup")
    assert has_element?(view, "#day-2026-12-02 [data-fly-title] span", "Tacos")
    # Still open, with both ticked; still one day planned.
    assert has_element?(view, "#picker-done")
    assert has_element?(view, "#choices button .hero-check-mini")
    assert has_element?(view, "#plan-tab", "1/7")
    assert has_element?(view, "#week-progress")

    # Planning a meal the day has already doesn't plan it twice.
    Kitchen.plan_day!(~D[2026-12-02], tacos.id, scope: account)
    assert length(Kitchen.list_week!(~D[2026-11-30], scope: account)) == 2

    # Both go on the shopping list.
    view |> element("#shop-tab") |> render_click()
    assert has_element?(view, "[phx-click*=toggle_planned]", "Soup")
    assert has_element?(view, "[phx-click*=toggle_planned]", "Tacos")
    view |> element("#plan-tab") |> render_click()

    view |> element("#pick-2026-12-02") |> render_click()
    view |> element("#choices button", "Soup") |> render_click()
    refute has_element?(view, "#day-2026-12-02", "Soup")
    assert has_element?(view, "#day-2026-12-02", "Tacos")

    Kitchen.plan_day!(~D[2026-12-02], soup.id, scope: account)
    view |> element("#clear-2026-12-02") |> render_click()
    assert has_element?(view, "#plan-tab", "0/7")
    refute has_element?(view, "#week-progress")
  end

  test "tonight shows every meal planned for it", %{
    account: account,
    conn: conn,
    soup: soup,
    tacos: tacos
  } do
    Kitchen.plan_day!(DinnerPlansWeb.CoreComponents.today(), tacos.id, scope: account)
    Kitchen.plan_day!(DinnerPlansWeb.CoreComponents.today(), soup.id, scope: account)
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#tonight h2", "Tacos & Soup")
    assert has_element?(view, ~s(#tonight a[href="/meals/#{soup.id}"]), "Soup")
    assert has_element?(view, ~s(#tonight a[href="https://example.com/tacos"]))
  end

  test "choosing a meal for every day sorts the week", %{conn: conn, soup: soup} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    for day <- 30..36, date = Date.add(~D[2026-11-30], day - 30) do
      refute has_element?(view, "#week-sorted")
      view |> element("#pick-#{date}") |> render_click()
      # Suggestions skip meals planned on another day, so search for it.
      view |> form("#meal-search", q: soup.title) |> render_change()
      view |> element("#choices button", soup.title) |> render_click()
    end

    assert has_element?(view, "#week-sorted")
  end

  test "the picker suggests most-cooked meals not already planned this week", %{
    account: account,
    conn: conn,
    soup: soup,
    tacos: tacos
  } do
    Kitchen.plan_day!(~D[2026-11-01], soup.id, scope: account)
    Kitchen.plan_day!(~D[2026-11-02], soup.id, scope: account)
    Kitchen.plan_day!(~D[2026-11-03], tacos.id, scope: account)
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#pick-2026-12-02") |> render_click()
    assert view |> element("#choices") |> render() =~ ~r/Soup.*Tacos/s

    # The day's picked meals come first, searched or not.
    Kitchen.plan_day!(~D[2026-12-04], tacos.id, scope: account)
    view |> element("#pick-2026-12-04") |> render_click()
    assert view |> element("#choices") |> render() =~ ~r/Tacos.*Soup/s
    view |> form("#meal-search", q: "o") |> render_change()
    assert view |> element("#choices") |> render() =~ ~r/Tacos.*Soup/s
    view |> element("#choices button", "Tacos") |> render_click()
    view |> element("#picker-done") |> render_click()

    view |> element("#pick-2026-12-02") |> render_click()
    view |> element("#choices button", "Soup") |> render_click()
    view |> element("#pick-2026-12-03") |> render_click()
    refute has_element?(view, "#choices button", "Soup")
    assert has_element?(view, "#choices button", "Tacos")
  end

  test "the picker can list every meal", %{account: account, conn: conn, soup: soup} do
    Kitchen.plan_day!(~D[2026-12-03], soup.id, scope: account)
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#pick-2026-12-02") |> render_click()
    refute has_element?(view, "#choices button", "Soup")
    view |> element("#view-all") |> render_click()
    assert has_element?(view, "#choices button", "Soup")
    refute has_element?(view, "#view-all")
  end

  test "a search that finds nothing offers a new meal with that title", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#pick-2026-12-02") |> render_click()
    view |> form("#meal-search", q: "Lasagne") |> render_change()
    view |> element("#add-meal") |> render_click()

    {path, _flash} = assert_redirect(view)
    {:ok, form, _html} = live(conn, path)
    assert form |> element("#meal-title") |> render() =~ ~s(value="Lasagne")
  end

  test "tonight's dinner shows on top with its recipe", %{
    account: account,
    conn: conn,
    tacos: tacos
  } do
    {:ok, view, _html} = live(conn, ~p"/")
    refute has_element?(view, "#tonight")

    Kitchen.plan_day!(DinnerPlansWeb.CoreComponents.today(), tacos.id, scope: account)
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#tonight", "Tacos")
    assert has_element?(view, ~s(#tonight a[href="https://example.com/tacos"]))
  end

  test "a day can be eating out instead of its meals", %{
    account: account,
    conn: conn,
    soup: soup,
    tacos: tacos
  } do
    Kitchen.plan_day!(~D[2026-12-02], soup.id, scope: account)
    Kitchen.plan_day!(~D[2026-12-02], tacos.id, scope: account)
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#pick-2026-12-02") |> render_click()
    view |> element("#eat-out") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "No cooking")
    refute has_element?(view, "#day-2026-12-02", "Soup")
    refute has_element?(view, "#day-2026-12-02", "Tacos")
    # It counts as planned but buys nothing.
    assert has_element?(view, "#plan-tab", "1/7")
    view |> element("#shop-tab") |> render_click()
    refute has_element?(view, "[phx-click*=toggle_planned]")

    view |> element("#plan-tab") |> render_click()
    view |> element("#pick-2026-12-02") |> render_click()
    assert has_element?(view, "#eat-out .text-success")
    view |> element("#choices button", "Soup") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Soup")

    view |> element("#pick-2026-12-02") |> render_click()
    view |> element("#eat-out") |> render_click()
    view |> element("#clear-2026-12-02") |> render_click()
    refute has_element?(view, "#day-2026-12-02", "No cooking")
    assert has_element?(view, "#plan-tab", "0/7")
  end

  test "tonight shows eating out", %{account: account, conn: conn} do
    Kitchen.plan_day!(DinnerPlansWeb.CoreComponents.today(), nil, %{eating_out: true},
      scope: account
    )

    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#tonight", "No cooking")
    refute has_element?(view, "#tonight a")
  end

  test "deleting a meal empties its days", %{account: account, conn: conn, soup: soup} do
    Kitchen.plan_day!(~D[2026-12-02], soup.id, scope: account)
    Kitchen.destroy_meal!(soup, scope: account)

    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    refute has_element?(view, "#day-2026-12-02", "Soup")
  end
end
