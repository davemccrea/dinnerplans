defmodule EasymealsWeb.WeekLiveTest do
  use EasymealsWeb.ConnCase

  import Phoenix.LiveViewTest
  alias Easymeals.Kitchen

  setup do
    %{
      soup: Kitchen.create_meal!(%{title: "Soup"}),
      tacos: Kitchen.create_meal!(%{title: "Tacos", links: ["https://example.com/tacos"]})
    }
  end

  test "plans a day from a searchable list and keeps it across weeks", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    # A Wednesday opens its Monday-to-Sunday week.
    assert has_element?(view, "#day-2026-11-30")
    assert has_element?(view, "#day-2026-12-06")
    refute has_element?(view, "#day-2026-12-07")

    view |> element("#pick-2026-12-02-dinner") |> render_click()
    view |> form("#meal-search", q: "tac") |> render_change()
    refute has_element?(view, "#choices button", "Soup")

    view |> element("#choices button", "Tacos") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Tacos")
    refute has_element?(view, "#meal-picker")

    # Reopening a planned day shows its meal, and choosing another swaps it.
    view |> element("#pick-2026-12-02-dinner") |> render_click()
    assert has_element?(view, "#meal-picker", "Now: Tacos")
    view |> element("#choices button", "Soup") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Soup")
    refute has_element?(view, "#meal-picker")

    view |> element("#next-week") |> render_click()
    assert has_element?(view, "#day-2026-12-07")
    view |> element("#previous-week") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Soup")

    view |> element("#clear-2026-12-02-dinner") |> render_click()
    refute has_element?(view, "#day-2026-12-02", "Soup")
    refute has_element?(view, "#clear-2026-12-02-dinner")
  end

  test "choosing a meal for every day sorts the week", %{conn: conn, soup: soup} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    for day <- 30..36, date = Date.add(~D[2026-11-30], day - 30) do
      refute has_element?(view, "#week-sorted")
      view |> element("#pick-#{date}-dinner") |> render_click()
      view |> element("#choices button", soup.title) |> render_click()
    end

    assert has_element?(view, "#week-sorted")
  end

  test "a day can have a lunch as well as its dinner", %{conn: conn, soup: soup, tacos: tacos} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#pick-2026-12-02-dinner") |> render_click()
    view |> element("#choices button", "Tacos") |> render_click()
    view |> element("#pick-2026-12-02-lunch") |> render_click()
    assert has_element?(view, "#meal-picker h2", "Lunch")
    view |> element("#choices button", soup.title) |> render_click()

    assert has_element?(view, "#pick-2026-12-02-lunch", "Soup")
    assert has_element?(view, "#day-2026-12-02", tacos.title)
    # Lunches don't count towards planning the week's dinners.
    assert has_element?(view, "#plan-tab", "1/7")

    view |> element("#clear-2026-12-02-lunch") |> render_click()
    refute has_element?(view, "#pick-2026-12-02-lunch", "Soup")
    assert has_element?(view, "#day-2026-12-02", tacos.title)
  end

  test "a search that finds nothing offers a new meal with that title", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    view |> element("#pick-2026-12-02-dinner") |> render_click()
    view |> form("#meal-search", q: "Lasagne") |> render_change()
    view |> element("#add-meal") |> render_click()

    {path, _flash} = assert_redirect(view)
    {:ok, form, _html} = live(conn, path)
    assert form |> element("#meal-title") |> render() =~ ~s(value="Lasagne")
  end

  test "tonight's dinner shows on top with its recipe", %{conn: conn, tacos: tacos} do
    {:ok, view, _html} = live(conn, ~p"/")
    refute has_element?(view, "#tonight")

    Kitchen.plan_day!(Date.utc_today(), tacos.id)
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#tonight", "Tacos")
    assert has_element?(view, ~s(#tonight a[href="https://example.com/tacos"]))
  end

  test "deleting a meal empties its days", %{conn: conn, soup: soup} do
    Kitchen.plan_day!(~D[2026-12-02], soup.id)
    Kitchen.destroy_meal!(soup)

    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    refute has_element?(view, "#day-2026-12-02", "Soup")
  end
end
