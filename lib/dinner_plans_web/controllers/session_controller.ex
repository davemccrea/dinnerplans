defmodule DinnerPlansWeb.SessionController do
  use DinnerPlansWeb, :controller

  alias DinnerPlans.{Accounts, Kitchen}
  alias DinnerPlansWeb.AccountAuth

  def new(conn, _params) do
    render(conn, :new, form: Phoenix.Component.to_form(%{"email" => ""}, as: "account"))
  end

  def create(conn, %{"account" => %{"email" => email, "password" => password}}) do
    case Accounts.sign_in(email, password) do
      {:ok, account} ->
        # Brings in a new account's lists and catalog, and freshens a returning one's.
        conn =
          case Kitchen.sync_bring(scope: account) do
            :ok ->
              conn

            {:error, error} ->
              put_flash(conn, :error, "Couldn't sync with Bring!: #{Exception.message(error)}")
          end

        AccountAuth.sign_in(conn, account)

      {:error, message} ->
        conn
        |> put_flash(:error, message)
        |> render(:new, form: Phoenix.Component.to_form(%{"email" => email}, as: "account"))
    end
  end

  def delete(conn, _params), do: AccountAuth.sign_out(conn)
end
