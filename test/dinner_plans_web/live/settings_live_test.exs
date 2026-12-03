defmodule DinnerPlansWeb.SettingsLiveTest do
  use DinnerPlansWeb.ConnCase

  import Phoenix.LiveViewTest
  alias DinnerPlans.BringStub

  setup :sign_in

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

  test "a failed sync shows the reason", %{conn: conn} do
    BringStub.stub([])
    {:ok, view, _html} = live(conn, ~p"/settings")

    # Bring! stops accepting the account's refresh token.
    DinnerPlans.Accounts.upsert_account!(%{
      bring_uuid: "user-1",
      email: "family@example.com",
      refresh_token: "revoked"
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

  test "offers system, light and dark themes", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")

    for theme <- ~w(system caramellatte coffee) do
      assert has_element?(view, ~s(#theme-picker button[data-phx-theme="#{theme}"]))
    end
  end
end
