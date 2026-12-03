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
      accept [:bring_uuid, :email, :refresh_token]
      upsert? true
      upsert_identity :unique_bring_uuid
      upsert_fields [:email, :refresh_token, :updated_at]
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
    timestamps()
  end

  identities do
    identity :unique_bring_uuid, [:bring_uuid]
  end

  defimpl Ash.Scope.ToOpts do
    def get_actor(account), do: {:ok, account}
    def get_tenant(account), do: {:ok, account.id}
    def get_context(_), do: :error
    def get_tracer(_), do: :error
    def get_authorize?(_), do: :error
  end
end
