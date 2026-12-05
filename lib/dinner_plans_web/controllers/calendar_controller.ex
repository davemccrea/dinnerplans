defmodule DinnerPlansWeb.CalendarController do
  use DinnerPlansWeb, :controller

  alias DinnerPlans.Accounts
  alias DinnerPlans.Kitchen
  alias DinnerPlansWeb.CalendarFeed

  # No sign-in: calendar apps can't, so the secret token in the URL is the key.
  def show(conn, %{"file" => file}) do
    with {:ok, token} <- token(file),
         %Accounts.Account{} = account <- Accounts.get_account_by_calendar_token!(token) do
      Gettext.put_locale(DinnerPlansWeb.Gettext, binary_part(account.locale, 0, 2))
      today = Accounts.today(account)
      dinners = Kitchen.list_dinners!(Date.add(today, -7), Date.add(today, 7), scope: account)

      conn
      |> put_resp_content_type("text/calendar")
      |> send_resp(200, CalendarFeed.render(gettext("Dinners"), dinners, &url(~p"/meals/#{&1}")))
    else
      _ -> send_resp(conn, 404, "Not found")
    end
  end

  defp token(file) do
    case String.split(file, ".ics") do
      [token, ""] -> Ecto.UUID.cast(token)
      _ -> :error
    end
  end
end
