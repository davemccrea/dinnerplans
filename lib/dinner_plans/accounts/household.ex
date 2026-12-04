defmodule DinnerPlans.Accounts.Household do
  @moduledoc """
  People who plan and shop together. It's the tenant every Kitchen record
  belongs to; each member signs in with their own Bring! account.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Accounts,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "households"
    repo DinnerPlans.Repo
  end

  actions do
    defaults [:read, create: []]

    read :by_invite_token do
      argument :token, :uuid, allow_nil?: false
      get? true
      filter expr(invite_token == ^arg(:token))
    end

    update :reset_calendar_token do
      description "A new calendar feed link; the old one stops working."
      accept []
      require_atomic? false
      change set_attribute(:calendar_token, &Ash.UUID.generate/0)
    end

    update :new_invite do
      description "A new invite link; any earlier one stops working."
      accept []
      require_atomic? false
      change set_attribute(:invite_token, &Ash.UUID.generate/0)
    end

    update :set_servings do
      description "How many the household cooks for; Claude's suggested amounts follow it."
      accept [:servings]
    end

    update :use_invite do
      description "An invite works once."
      accept []
      change set_attribute(:invite_token, nil)
    end
  end

  attributes do
    uuid_primary_key :id

    # The secret in the calendar feed's URL: calendar apps can't sign in.
    attribute :calendar_token, :uuid do
      allow_nil? false
      default &Ash.UUID.generate/0
      sensitive? true
    end

    # The secret in the invite link; nil when there's no open invite.
    attribute :invite_token, :uuid, sensitive?: true

    attribute :servings, :integer do
      allow_nil? false
      default 4
      constraints min: 1, max: 12
      public? true
    end

    timestamps()
  end

  relationships do
    has_many :accounts, DinnerPlans.Accounts.Account
  end

  identities do
    identity :unique_calendar_token, [:calendar_token]
    identity :unique_invite_token, [:invite_token]
  end
end
