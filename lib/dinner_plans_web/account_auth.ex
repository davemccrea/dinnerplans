defmodule DinnerPlansWeb.AccountAuth do
  @moduledoc """
  Keeps the signed-in account's id in the session and assigns the account as
  `current_scope`, which every Kitchen call takes as `scope:`.
  """
  use DinnerPlansWeb, :verified_routes

  import Plug.Conn
  import Phoenix.Controller

  alias DinnerPlans.Accounts

  @doc "Assigns the signed-in account, or nil."
  def fetch_current_scope(conn, _opts) do
    account = account(get_session(conn, :account_id))
    put_locale(account)
    assign(conn, :current_scope, account)
  end

  @doc "Sends anyone not signed in to the sign-in page."
  def require_account(conn, _opts) do
    if conn.assigns.current_scope do
      conn
    else
      conn |> redirect(to: ~p"/sign-in") |> halt()
    end
  end

  def on_mount(:require_account, _params, session, socket) do
    socket =
      Phoenix.Component.assign_new(socket, :current_scope, fn ->
        account(session["account_id"])
      end)

    if socket.assigns.current_scope do
      put_locale(socket.assigns.current_scope)
      {:cont, socket}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: ~p"/sign-in")}
    end
  end

  def sign_in(conn, account) do
    conn
    |> renew_session()
    |> put_session(:account_id, account.id)
    |> redirect(to: ~p"/")
  end

  def sign_out(conn) do
    conn |> renew_session() |> redirect(to: ~p"/sign-in")
  end

  # A fresh session id stops session fixation.
  defp renew_session(conn) do
    conn |> configure_session(renew: true) |> clear_session()
  end

  # Gettext's locale is the language half of the account's: "sv-SE" -> "sv".
  defp put_locale(nil), do: :ok

  # The time zone rides along in the process, like the locale, for `today/0`.
  defp put_locale(account) do
    Process.put(:time_zone, account.time_zone)
    Gettext.put_locale(DinnerPlansWeb.Gettext, binary_part(account.locale, 0, 2))
  end

  defp account(nil), do: nil
  defp account(id), do: Accounts.get_signed_in_account!(id)
end
