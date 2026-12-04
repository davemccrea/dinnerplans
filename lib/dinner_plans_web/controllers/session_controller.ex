defmodule DinnerPlansWeb.SessionController do
  use DinnerPlansWeb, :controller

  alias DinnerPlans.Accounts
  alias DinnerPlans.Kitchen
  alias DinnerPlansWeb.AccountAuth

  # Through an invite link (/join/:invite), signing in joins that household.
  def new(conn, params) do
    render(conn, :new, form: form(%{"email" => "", "invite" => params["invite"]}))
  end

  def create(conn, %{"account" => %{"email" => email, "password" => password} = params}) do
    invite = if params["invite"] in [nil, ""], do: nil, else: params["invite"]

    case Accounts.sign_in(email, password, invite) do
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
        |> render(:new, form: form(%{"email" => email, "invite" => invite}))
    end
  end

  defp form(params), do: Phoenix.Component.to_form(params, as: "account")

  def delete(conn, _params), do: AccountAuth.sign_out(conn)
end
