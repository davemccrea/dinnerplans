defmodule DinnerPlans.Kitchen.HouseholdOwned do
  @moduledoc """
  A Kitchen record owned by a household (the tenant, in `account_id`), whose every
  change reaches the household's open pages; see `DinnerPlans.Kitchen.subscribe/1`.
  """
  use Spark.Dsl.Fragment, of: Ash.Resource, notifiers: [Ash.Notifier.PubSub]

  pub_sub do
    module DinnerPlansWeb.Endpoint
    prefix "kitchen"
    publish_all :create, [:account_id]
    publish_all :update, [:account_id]
    publish_all :destroy, [:account_id]
  end

  multitenancy do
    strategy :attribute
    attribute :account_id
  end

  relationships do
    belongs_to :household, DinnerPlans.Accounts.Household,
      source_attribute: :account_id,
      allow_nil?: false
  end
end
