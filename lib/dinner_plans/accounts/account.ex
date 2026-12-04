defmodule DinnerPlans.Accounts.Account do
  @moduledoc """
  One Bring! account. Everything in the kitchen belongs to an account (it's the
  tenant), and an account is the scope passed to every Kitchen call.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Accounts,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "accounts"
    repo DinnerPlans.Repo
  end

  actions do
    defaults [:read]

    read :signed_in do
      description "Accounts whose Bring! refresh token still works, as far as we know."
      filter expr(not is_nil(refresh_token))
    end

    create :upsert do
      # The locale only seeds a new account; a returning one keeps its choice.
      accept [:bring_uuid, :email, :refresh_token, :locale]
      upsert? true
      upsert_identity :unique_bring_uuid
      upsert_fields [:email, :refresh_token, :updated_at]
    end

    read :by_calendar_token do
      argument :token, :uuid, allow_nil?: false
      get? true
      filter expr(calendar_token == ^arg(:token))
    end

    update :reset_calendar_token do
      description "A new calendar feed link; the old one stops working."
      accept []
      require_atomic? false
      change set_attribute(:calendar_token, &Ash.UUID.generate/0)
    end

    update :set_locale do
      accept [:locale]
    end

    update :expire do
      description "Forgets the refresh token after Bring! rejects it, which signs the account out."
      accept []
      require_atomic? false
      change set_attribute(:refresh_token, nil)
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :bring_uuid, :string, allow_nil?: false
    attribute :email, :string, allow_nil?: false, public?: true
    attribute :refresh_token, DinnerPlans.Accounts.EncryptedString, sensitive?: true

    attribute :locale, :string do
      description "The app's language and the Bring! catalog's: en-GB or sv-SE."
      allow_nil? false
      default "en-GB"
      public? true
      constraints match: ~r/\A(en-GB|sv-SE)\z/
    end

    # The secret in the calendar feed's URL: calendar apps can't sign in.
    attribute :calendar_token, :uuid do
      allow_nil? false
      default &Ash.UUID.generate/0
      sensitive? true
    end

    timestamps()
  end

  identities do
    identity :unique_bring_uuid, [:bring_uuid]
    identity :unique_calendar_token, [:calendar_token]
  end

  defimpl Ash.Scope.ToOpts do
    def get_actor(account), do: {:ok, account}
    def get_tenant(account), do: {:ok, account.id}
    def get_context(_), do: :error
    def get_tracer(_), do: :error
    def get_authorize?(_), do: :error
  end
end
