defmodule DinnerPlans.Accounts do
  @moduledoc """
  Accounts, one per Bring! account, and the households they plan in. People
  sign in with their Bring! email and password; the app keeps only Bring!'s
  refresh token, encrypted. A first sign-in starts a household, unless it comes
  through another household's invite link.
  """
  use Ash.Domain, otp_app: :dinner_plans

  alias DinnerPlans.Accounts.Account
  alias DinnerPlans.Accounts.Household
  alias DinnerPlans.Bring.Client

  resources do
    resource Account do
      define :get_signed_in_account, action: :signed_in, get_by: [:id], not_found_error?: false
      define :list_signed_in_accounts, action: :signed_in
      define :upsert_account, action: :upsert
      define :expire_account, action: :expire
      define :set_account_locale, action: :set_locale, args: [:locale]
      define :set_account_theme, action: :set_theme, args: [:theme]
      define :set_account_time_zone, action: :set_time_zone, args: [:time_zone]
      define :set_account_profile, action: :set_profile

      define :get_account_photo,
        action: :photo,
        args: [:id, :household_id],
        not_found_error?: false

      define :get_account_by_bring_uuid,
        action: :by_bring_uuid,
        args: [:bring_uuid],
        not_found_error?: false

      define :list_signed_in_members, action: :signed_in_members, args: [:household_id]

      define :get_account_by_calendar_token,
        action: :by_calendar_token,
        args: [:token],
        not_found_error?: false
    end

    resource Household do
      define :create_household, action: :create
      define :get_household, action: :read, get_by: [:id]

      define :get_household_by_invite,
        action: :by_invite_token,
        args: [:token],
        not_found_error?: false

      define :new_invite, action: :new_invite
      define :use_invite, action: :use_invite
      define :reset_calendar_token, action: :reset_calendar_token
      define :set_servings, action: :set_servings, args: [:servings]
    end
  end

  @doc """
  Signs in with Bring!, if the email is on `ALLOWED_EMAILS`. With an invite
  token, the account joins that household and the invite is used up. Returns
  the account or a message to show.
  """
  def sign_in(email, password, invite \\ nil) do
    email = String.trim(email)

    with :ok <- check_allowed(email),
         {:ok, bring} <- bring_sign_in(email, password),
         {:ok, household_id} <- household_id(bring.bring_uuid, invite) do
      profile =
        case Client.profile(%{uuid: bring.bring_uuid, token: bring.token}) do
          {:ok, profile} -> profile
          _ -> %{locale: "en-GB", name: nil, photo: nil}
        end

      {:ok,
       bring
       |> Map.delete(:token)
       |> Map.merge(profile)
       |> Map.put(:household_id, household_id)
       |> upsert_account!()}
    end
  end

  # Joining keeps nothing of the account's old household; it isn't merged.
  defp household_id(_bring_uuid, invite) when is_binary(invite) do
    with {:ok, token} <- Ecto.UUID.cast(invite),
         %Household{} = household <- get_household_by_invite!(token) do
      {:ok, use_invite!(household).id}
    else
      _ -> {:error, "That invite link has been used or replaced; ask for a new one."}
    end
  end

  defp household_id(bring_uuid, nil) do
    case get_account_by_bring_uuid!(bring_uuid) do
      %Account{household_id: id} -> {:ok, id}
      nil -> {:ok, create_household!().id}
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

  @doc "Which day is today for the account, in its own time zone."
  def today(%Account{time_zone: zone}), do: DateTime.to_date(DateTime.now!(zone))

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
      # Its stored token no longer decrypts, as after a change of secret key.
      %Account{refresh_token: nil} = account ->
        expire_account!(account)
        {:error, "Bring! signed you out; sign in again"}

      nil ->
        {:error, "Bring! signed you out; sign in again"}

      result ->
        result
    end
  end
end
