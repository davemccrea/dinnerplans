defmodule DinnerPlansWeb.CalendarControllerTest do
  use DinnerPlansWeb.ConnCase, async: false

  alias DinnerPlans.Accounts
  alias DinnerPlans.Kitchen
  alias DinnerPlansWeb.CalendarFeed

  test "lists a week either side of today, skipping eating out and other accounts", %{conn: conn} do
    account = account_fixture()
    other = account_fixture(%{bring_uuid: "user-2", email: "other@example.com"})
    today = Accounts.today(account)
    soup = Kitchen.create_meal!(%{title: "Soup, with bread"}, scope: account)
    Kitchen.plan_day!(Date.add(today, -7), soup.id, scope: account)
    Kitchen.plan_day!(Date.add(today, 7), soup.id, scope: account)
    Kitchen.plan_day!(Date.add(today, 8), soup.id, scope: account)
    bread = Kitchen.create_meal!(%{title: "Bread"}, scope: account)
    Kitchen.plan_day!(Date.add(today, 7), bread.id, scope: account)
    Kitchen.plan_day!(today, nil, %{eating_out: true}, scope: account)
    tacos = Kitchen.create_meal!(%{title: "Tacos"}, scope: other)
    Kitchen.plan_day!(today, tacos.id, scope: other)

    token = Accounts.get_household!(account.household_id).calendar_token
    body = conn |> get(~p"/calendar/#{"#{token}.ics"}") |> response(200)

    assert body =~ "X-WR-CALNAME:Dinners\r\n"
    assert length(String.split(body, "BEGIN:VEVENT")) == 3
    assert body =~ "SUMMARY:Soup\\, with bread\r\n"
    # A day's meals share one event.
    assert body =~ "SUMMARY:Soup\\, with bread & Bread\r\n"
    assert body =~ "DTSTART;VALUE=DATE:#{Calendar.strftime(Date.add(today, -7), "%Y%m%d")}"
    assert body =~ "URL:#{url(~p"/meals/#{soup}")}\r\n"
    refute body =~ "Tacos"
  end

  test "an unknown or reset token is not found", %{conn: conn} do
    household = Accounts.get_household!(account_fixture().household_id)
    Accounts.reset_calendar_token!(household)

    assert conn |> get(~p"/calendar/#{"#{household.calendar_token}.ics"}") |> response(404)
    assert conn |> get(~p"/calendar/not-a-token.ics") |> response(404)
    assert conn |> get(~p"/calendar/#{Ecto.UUID.generate()}") |> response(404)
  end

  test "long lines fold at 75 bytes without splitting a character" do
    day = %{id: "d", date: ~D[2026-12-04], meal: %{title: String.duplicate("å", 60)}}
    body = CalendarFeed.render("Dinners", [day], fn _ -> "http://x" end)

    lines = String.split(body, "\r\n")
    assert Enum.all?(lines, &(byte_size(&1) <= 75 and String.valid?(&1)))
    unfolded = String.replace(body, "\r\n ", "")
    assert unfolded =~ "SUMMARY:" <> String.duplicate("å", 60) <> "\r\n"
  end
end
