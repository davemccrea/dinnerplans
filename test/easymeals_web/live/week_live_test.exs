defmodule EasymealsWeb.WeekLiveTest do
  use EasymealsWeb.ConnCase

  import Phoenix.LiveViewTest
  alias Easymeals.Kitchen

  setup do
    %{
      soup: Kitchen.create_meal!(%{title: "Soup"}),
      tacos: Kitchen.create_meal!(%{title: "Tacos"})
    }
  end

  test "plans a day from a searchable list and keeps it across weeks", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")

    # A Wednesday opens its Monday-to-Sunday week.
    assert has_element?(view, "#day-2026-11-30")
    assert has_element?(view, "#day-2026-12-06")
    refute has_element?(view, "#day-2026-12-07")

    view |> element("#day-2026-12-02 button") |> render_click()
    view |> form("#meal-search", q: "tac") |> render_change()
    refute has_element?(view, "#choices button", "Soup")

    view |> element("#choices button", "Tacos") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Tacos")
    refute has_element?(view, "#meal-picker")

    view |> element("#next-week") |> render_click()
    assert has_element?(view, "#day-2026-12-07")
    view |> element("#previous-week") |> render_click()
    assert has_element?(view, "#day-2026-12-02", "Tacos")

    view |> element("#day-2026-12-02 button") |> render_click()
    view |> element("#clear-day") |> render_click()
    refute has_element?(view, "#day-2026-12-02", "Tacos")
  end

  test "deleting a meal empties its days", %{conn: conn, soup: soup} do
    Kitchen.plan_day!(~D[2026-12-02], soup.id)
    Kitchen.destroy_meal!(soup)

    {:ok, view, _html} = live(conn, ~p"/?week=2026-12-02")
    refute has_element?(view, "#day-2026-12-02", "Soup")
  end
end
