defmodule DinnerPlans.Kitchen.BringList do
  @moduledoc "A Bring! list; each one stands for a shop. `uuid` is Bring!'s id for it."
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshOban]

  require Ash.Query

  postgres do
    table "bring_lists"
    repo DinnerPlans.Repo
  end

  oban do
    scheduled_actions do
      schedule :daily_sync, "0 4 * * *" do
        action :sync
        queue :default
        # One job per household with a signed-in member.
        list_tenants fn ->
          DinnerPlans.Accounts.list_signed_in_accounts!()
          |> Enum.map(& &1.household_id)
          |> Enum.uniq()
        end

        worker_module_name DinnerPlans.Kitchen.BringList.AshOban.ActionWorker.DailySync
      end
    end
  end

  actions do
    defaults [:read, :destroy]

    read :default do
      get? true
      filter expr(default == true)
    end

    create :upsert do
      accept [:uuid, :name]
      upsert? true
      upsert_identity :unique_uuid
      upsert_fields [:name]
    end

    update :make_default do
      accept []
      require_atomic? false
      change set_attribute(:default, true)

      change after_action(fn changeset, list, _context ->
               __MODULE__
               |> Ash.Query.filter(uuid != ^list.uuid and default == true)
               |> Ash.bulk_update!(:unset_default, %{}, tenant: changeset.tenant)

               {:ok, list}
             end)
    end

    update :unset_default do
      accept []
      change set_attribute(:default, false)
    end

    action :sync do
      description "Fetch the account's lists and the catalog in every offered language from Bring!"
      run DinnerPlans.Kitchen.SyncBring
    end
  end

  # Every change reaches the household's open pages; see Kitchen.subscribe/1.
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

  attributes do
    uuid_primary_key :id
    attribute :account_id, :uuid, allow_nil?: false
    attribute :uuid, :string, allow_nil?: false, public?: true
    attribute :name, :string, allow_nil?: false, public?: true
    attribute :default, :boolean, default: false, allow_nil?: false, public?: true
  end

  # Bring!'s own uuid; two accounts may share a list, so it's unique per account only.
  identities do
    identity :unique_uuid, [:uuid]
  end
end
