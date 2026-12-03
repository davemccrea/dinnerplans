defmodule Easymeals.Kitchen.MealFile do
  @moduledoc "A recipe PDF or photo, stored in Postgres."
  use Ash.Resource,
    otp_app: :easymeals,
    domain: Easymeals.Kitchen,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "meal_files"
    repo Easymeals.Repo

    references do
      reference :meal, on_delete: :delete
    end
  end

  actions do
    defaults [:read, :destroy, create: [:meal_id, :filename, :content_type, :data]]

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
    belongs_to :meal, Easymeals.Kitchen.Meal, allow_nil?: false, public?: true
  end

  @types %{
    ".pdf" => "application/pdf",
    ".jpg" => "image/jpeg",
    ".jpeg" => "image/jpeg",
    ".png" => "image/png",
    ".heic" => "image/heic"
  }

  @doc "The upload extensions allowed."
  def extensions, do: Map.keys(@types)

  @doc "The content type to serve a file as, from its extension rather than what the browser claimed."
  def content_type(filename), do: Map.fetch!(@types, String.downcase(Path.extname(filename)))
end
