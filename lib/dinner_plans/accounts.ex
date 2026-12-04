defmodule DinnerPlans.Accounts do
  @moduledoc """
  Accounts, one per Bring! account. People sign in with their Bring! email and
  password; the app keeps only Bring!'s refresh token, encrypted.
  """
  use Ash.Domain, otp_app: :dinner_plans

  alias DinnerPlans.Accounts.Account
  alias DinnerPlans.Bring.Client

  resources do
    resource Account do
      define :get_signed_in_account, action: :signed_in, get_by: [:id], not_found_error?: false
      define :list_signed_in_accounts, action: :signed_in
      define :upsert_account, action: :upsert
      define :expire_account, action: :expire
      define :set_account_locale, action: :set_locale, args: [:locale]

      define :get_account_by_calendar_token,
        action: :by_calendar_token,
        args: [:token],
        not_found_error?: false

      define :reset_calendar_token, action: :reset_calendar_token
    end
  end

  @doc "Signs in with Bring!, if the email is on `ALLOWED_EMAILS`. Returns the account or a message to show."
  def sign_in(email, password) do
    email = String.trim(email)

    with :ok <- check_allowed(email),
         {:ok, bring} <- bring_sign_in(email, password) do
      locale = Client.locale(%{uuid: bring.bring_uuid, token: bring.token})
      {:ok, bring |> Map.delete(:token) |> Map.put(:locale, locale) |> upsert_account!()}
    end
  end

  defp check_allowed(email) do
    allowed = Application.get_env(:dinner_plans, :allowed_emails, [])

    if String.downcase(email) in Enum.map(allowed, &String.downcase/1),
      do: :ok,
      else: {:error, "#{email} isn't invited to DinnerPlans yet."}
  end

  defp bring_sign_in(email, password) do
    case Client.sign_in(email, password) do
      {:error, :rejected} -> {:error, "Bring! doesn't know that email and password."}
      result -> result
    end
  end

  @doc """
  A fresh Bring! session for the account. If Bring! rejects its refresh token,
  the account is signed out everywhere.
  """
  def bring_session(account_id) do
    with %Account{refresh_token: token} = account when is_binary(token) <-
           get_signed_in_account!(account_id),
         {:error, :rejected} <- Client.refresh(account.bring_uuid, token) do
      expire_account!(account)
      {:error, "Bring! signed you out; sign in again"}
    else
      nil -> {:error, "Bring! signed you out; sign in again"}
      result -> result
    end
  end
end
