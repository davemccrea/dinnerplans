defmodule Easymeals.Kitchen.BringList do
  @moduledoc "A Bring! list; each one stands for a shop."
  use Ash.Resource,
    otp_app: :easymeals,
    domain: Easymeals.Kitchen,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban]

  require Ash.Query

  postgres do
    table "bring_lists"
    repo Easymeals.Repo
  end

  oban do
    scheduled_actions do
      schedule :daily_sync, "0 4 * * *" do
        action :sync
        queue :default
        worker_module_name Easymeals.Kitchen.BringList.AshOban.ActionWorker.DailySync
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
      upsert_fields [:name]
    end

    update :make_default do
      accept []
      require_atomic? false
      change set_attribute(:default, true)

      change after_action(fn _changeset, list, _context ->
               __MODULE__
               |> Ash.Query.filter(uuid != ^list.uuid and default == true)
               |> Ash.bulk_update!(:unset_default, %{})

               {:ok, list}
             end)
    end

    update :unset_default do
      accept []
      change set_attribute(:default, false)
    end

    action :sync do
      description "Fetch the lists and the en-GB catalog from Bring!"
      run Easymeals.Kitchen.SyncBring
    end
  end

  attributes do
    attribute :uuid, :string, primary_key?: true, allow_nil?: false, public?: true
    attribute :name, :string, allow_nil?: false, public?: true
    attribute :default, :boolean, default: false, allow_nil?: false, public?: true
  end
end
