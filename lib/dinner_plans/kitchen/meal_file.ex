defmodule DinnerPlans.Kitchen.MealFile do
  @moduledoc "A recipe PDF or photo, stored in Postgres."
  use Ash.Resource,
    otp_app: :dinner_plans,
    domain: DinnerPlans.Kitchen,
    data_layer: AshPostgres.DataLayer,
    fragments: [DinnerPlans.Kitchen.HouseholdOwned]

  postgres do
    table "meal_files"
    repo DinnerPlans.Repo

    references do
      reference :meal, on_delete: :delete
    end
  end

  actions do
    defaults [:read]

    create :create do
      accept [:meal_id, :filename, :data]
      change DinnerPlans.Kitchen.Changes.SetContentType
      change &forget_nutrition/2
    end

    destroy :destroy do
      primary? true
      require_atomic? false
      change &forget_nutrition/2
    end

    read :list do
      description "Files without their contents."
      prepare build(select: [:id, :meal_id, :filename, :content_type])
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :filename, :string, allow_nil?: false, public?: true
    attribute :content_type, :string, allow_nil?: false, public?: true
    attribute :data, :binary, allow_nil?: false, public?: true, sensitive?: true
  end

  relationships do
    belongs_to :meal, DinnerPlans.Kitchen.Meal, allow_nil?: false, public?: true
  end

  # Claude reads a meal's PDFs for its nutrition, so one coming or going makes a new estimate.
  defp forget_nutrition(changeset, context) do
    Ash.Changeset.after_action(changeset, fn _changeset, file ->
      if file.content_type == "application/pdf" do
        DinnerPlans.Kitchen.Meal
        |> Ash.get!(file.meal_id, Ash.Context.to_opts(context))
        |> Ash.Changeset.for_update(:forget_nutrition, %{}, Ash.Context.to_opts(context))
        |> Ash.update!()
      end

      {:ok, file}
    end)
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
