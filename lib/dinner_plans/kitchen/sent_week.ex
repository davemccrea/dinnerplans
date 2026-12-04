defmodule DinnerPlans.Kitchen.SentWeek do
  @moduledoc """
  When a week's shopping list was last sent to Bring!, how many items went, which
  ingredients they were, and a snapshot of the whole list then (every dinner and
  staple, ingredient id => details), so a later send only puts out what is new or changed.
  """
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub]

  postgres do
    table "sent_weeks"
    repo DinnerPlans.Repo
  end

  actions do
    defaults [:read, :destroy]

    create :record do
      accept [:monday, :item_count, :items, :sent_ids]
      upsert? true
      upsert_identity :unique_monday
      upsert_fields [:item_count, :items, :sent_ids, :sent_at]
      change set_attribute(:sent_at, &DateTime.utc_now/0)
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
    attribute :monday, :date, allow_nil?: false, public?: true
    attribute :item_count, :integer, allow_nil?: false, public?: true
    # Empty for weeks sent before snapshots, so all of their list counts as changed.
    attribute :items, :map, allow_nil?: false, default: %{}, public?: true
    # Every ingredient put on Bring! for the week, over all its sends.
    attribute :sent_ids, {:array, :uuid}, allow_nil?: false, default: [], public?: true
    attribute :sent_at, :utc_datetime_usec, allow_nil?: false, public?: true
  end

  identities do
    identity :unique_monday, [:monday]
  end

  @doc "The shopping list's items as a snapshot: ingredient id => details (\"\" for none)."
  def snapshot(groups),
    do:
      for(
        group <- groups,
        item <- group.items,
        into: %{},
        do: {item.ingredient.id, item.details || ""}
      )

  @doc "Ids of the items in `groups` not sent yet, or sent with other details."
  def changed(nil, groups), do: groups |> snapshot() |> Map.keys() |> MapSet.new()

  def changed(sent_week, groups) do
    for {id, details} <- snapshot(groups),
        sent_week.items[id] != details,
        into: MapSet.new(),
        do: id
  end
end
