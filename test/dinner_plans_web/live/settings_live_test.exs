defmodule DinnerPlansWeb.SettingsLiveTest do
  use DinnerPlansWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias DinnerPlans.BringStub

  setup :sign_in

  test "the version links to the changelog", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")

    {:ok, changelog, _html} =
      view |> element("#app-version a") |> render_click() |> follow_redirect(conn)

    assert render(changelog) =~ "v#{Application.spec(:dinner_plans, :vsn)}"
  end

  test "Sync now lists every Bring! list and the default can be changed", %{conn: conn} do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}, %{uuid: "ica", name: "ICA"}])
    {:ok, view, _html} = live(conn, ~p"/settings")
    assert has_element?(view, "#no-lists")

    view |> element("#sync-now") |> render_click()
    assert has_element?(view, "#list-lidl input[checked]")
    assert has_element?(view, "#list-ica")

    view |> element("#default-list-form") |> render_change(%{"uuid" => "ica"})
    assert has_element?(view, "#list-ica input[checked]")
    refute has_element?(view, "#list-lidl input[checked]")
  end

  test "the household size steps between 1 and 12, starting at 4", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")
    assert has_element?(view, "#servings-count", "4")

    for _ <- 1..3, do: view |> element("#servings-down") |> render_click()
    assert has_element?(view, "#servings-count", "1")
    assert has_element?(view, "#servings-down[disabled]")

    view |> element("#servings-up") |> render_click()
    {:ok, view, _html} = live(conn, ~p"/settings")
    assert has_element?(view, "#servings-count", "2")
  end

  test "choosing Svenska shows the app in Swedish", %{conn: conn, account: account} do
    BringStub.stub([])
    {:ok, view, _html} = live(conn, ~p"/settings")
    assert has_element?(view, "#language-en-GB[aria-pressed=true]")

    assert {:error, {:redirect, %{to: "/settings"}}} =
             view |> element("#language-sv-SE") |> render_click()

    assert DinnerPlans.Accounts.get_signed_in_account!(account.id).locale == "sv-SE"
    {:ok, view, html} = live(conn, ~p"/settings")
    assert html =~ "Inställningar"
    assert has_element?(view, "#language-sv-SE[aria-pressed=true]")
  end

  test "a failed sync shows the reason", %{conn: conn, account: account} do
    BringStub.stub([])
    {:ok, view, _html} = live(conn, ~p"/settings")

    # Bring! stops accepting the account's refresh token.
    DinnerPlans.Accounts.upsert_account!(%{
      bring_uuid: "user-1",
      email: "family@example.com",
      refresh_token: "revoked",
      household_id: account.household_id
    })

    assert view |> element("#sync-now") |> render_click() =~ "sign in again"
  end

  test "shows who is signed in and signs out", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")
    assert has_element?(view, "#signed-in-email", "family@example.com")

    conn = delete(conn, ~p"/sign-out")
    assert redirected_to(conn) == ~p"/sign-in"
    assert {:error, {:redirect, %{to: "/sign-in"}}} = live(recycle(conn), ~p"/settings")
  end

  test "Forget what was sent lets the whole list go out again", %{conn: conn, account: scope} do
    monday = Date.beginning_of_week(Date.utc_today())
    DinnerPlans.Kitchen.record_sent_week!(monday, 3, %{}, [], scope: scope)

    {:ok, view, _html} = live(conn, ~p"/settings")
    assert view |> element("#forget-sent") |> render_click() =~ "Forgot what was sent"
    refute DinnerPlans.Kitchen.get_sent_week!(monday, scope: scope)
  end

  test "offers daisyUI's themes", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")

    for theme <- ~w(light dark dracula nord caramellatte) do
      assert has_element?(view, ~s(select#theme-picker option[value="#{theme}"]))
    end
  end

  test "a picked theme is saved to the account and rendered on every page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")
    assert html_response(get(conn, ~p"/settings"), 200) =~ ~s(data-account-theme="">)

    render_hook(view, "set_theme", %{"theme" => "dracula"})
    assert html_response(get(conn, ~p"/settings"), 200) =~ ~s(data-account-theme="dracula">)

    # System: rendered empty, so each device drops the theme it kept and follows the phone.
    render_hook(view, "set_theme", %{"theme" => ""})
    assert html_response(get(conn, ~p"/settings"), 200) =~ ~s(data-account-theme="">)
  end

  test "a picked time zone is saved and decides which day the week page calls today", %{
    conn: conn,
    account: account
  } do
    # UTC+14 or UTC-11: whichever is on a different date from UTC right now.
    zone =
      Enum.find(
        ["Pacific/Kiritimati", "Pacific/Pago_Pago"],
        &(DateTime.to_date(DateTime.now!(&1)) != Date.utc_today())
      )

    {:ok, view, _html} = live(conn, ~p"/settings")
    view |> element("#time-zone-form") |> render_change(%{"time_zone" => zone})
    assert has_element?(view, ~s(#time-zone option[value="#{zone}"][selected]))

    assert {:error, _} = DinnerPlans.Accounts.set_account_time_zone(account, "Mars/Olympus")

    {:ok, week, _html} = live(conn, ~p"/")
    local_today = DateTime.to_date(DateTime.now!(zone))
    assert has_element?(week, "#day-#{local_today} .text-primary")
    refute has_element?(week, "#day-#{Date.utc_today()} .text-primary")
  end

  # The browser decides whether it shows (install_hint in layouts.ex); the page only offers it.
  test "signed-in pages carry the install hint, hidden until the browser shows it", %{conn: conn} do
    BringStub.stub([])
    {:ok, view, _html} = live(conn, ~p"/settings")

    assert has_element?(view, "#install-hint[hidden][phx-hook]")
    assert has_element?(view, ~s(#install-hint [data-action="dismiss"]))
  end

  test "the calendar link can be reset", %{conn: conn, account: account} do
    BringStub.stub([])
    {:ok, view, _html} = live(conn, ~p"/settings")
    old = DinnerPlans.Accounts.get_household!(account.household_id).calendar_token

    assert has_element?(view, ~s(#calendar-subscribe[href^="webcal://"][href$="#{old}.ics"]))
    assert has_element?(view, ~s(#calendar-copy[data-url$="#{old}.ics"]))

    view |> element("#calendar-reset") |> render_click()
    new = DinnerPlans.Accounts.get_household!(account.household_id).calendar_token
    assert new != old
    assert has_element?(view, ~s(#calendar-copy[data-url$="#{new}.ics"]))
  end

  test "an invite link can be made and replaced", %{conn: conn, account: account} do
    BringStub.stub([])
    {:ok, view, _html} = live(conn, ~p"/settings")
    refute has_element?(view, "#invite-copy")

    view |> element("#invite-new") |> render_click()
    first = DinnerPlans.Accounts.get_household!(account.household_id).invite_token
    assert has_element?(view, ~s(#invite-copy[data-url$="/join/#{first}"]))

    view |> element("#invite-new") |> render_click()
    refute DinnerPlans.Accounts.get_household!(account.household_id).invite_token == first
  end
end
