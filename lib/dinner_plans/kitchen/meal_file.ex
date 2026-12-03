defmodule DinnerPlans.Kitchen.MealFile do
  @moduledoc "A recipe PDF or photo, stored in Postgres."
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "meal_files"
    repo DinnerPlans.Repo

    references do
      reference :meal, on_delete: :delete
    end
  end

  actions do
    defaults [:read, :destroy]

    create :create do
      accept [:meal_id, :filename, :data]
      change DinnerPlans.Kitchen.Changes.SetContentType
    end

    read :list do
      description "Files without their contents."
      prepare build(select: [:id, :meal_id, :filename, :content_type])
    end
  end

  multitenancy do
    strategy :attribute
    attribute :account_id
  end

  attributes do
    uuid_primary_key :id
    attribute :account_id, :uuid, allow_nil?: false
    attribute :filename, :string, allow_nil?: false, public?: true
    attribute :content_type, :string, allow_nil?: false, public?: true
    attribute :data, :binary, allow_nil?: false, public?: true, sensitive?: true
  end

  relationships do
    belongs_to :meal, DinnerPlans.Kitchen.Meal, allow_nil?: false, public?: true
  end

  @doc "The upload extensions allowed, with the content type each is served as."
  def types do
    %{
      ".pdf" => "application/pdf",
      ".jpg" => "image/jpeg",
      ".jpeg" => "image/jpeg",
      ".png" => "image/png",
      ".heic" => "image/heic"
    }
  end
end
