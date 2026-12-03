defmodule EasymealsWeb.SettingsLiveTest do
  use EasymealsWeb.ConnCase

  import Phoenix.LiveViewTest
  alias Easymeals.BringStub

  setup do
    System.put_env("BRING_EMAIL", "family@example.com")
    System.put_env("BRING_PASSWORD", "secret")
    :ok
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

  test "a failed sync shows the reason", %{conn: conn} do
    System.delete_env("BRING_EMAIL")
    {:ok, view, _html} = live(conn, ~p"/settings")

    assert view |> element("#sync-now") |> render_click() =~ "BRING_EMAIL is not set"
  end

  test "offers system, light and dark themes", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")

    for theme <- ~w(system caramellatte coffee) do
      assert has_element?(view, ~s(#theme-picker button[data-phx-theme="#{theme}"]))
    end
  end
end
