defmodule DinnerPlans.Kitchen.Changes.SetContentType do
  @moduledoc "Serves a file by its extension rather than what the browser claimed; refuses other types."
  use Ash.Resource.Change

  @impl true
  def change(changeset, _opts, _context) do
    filename = Ash.Changeset.get_attribute(changeset, :filename) || ""
    extension = String.downcase(Path.extname(filename))

    case Map.fetch(DinnerPlans.Kitchen.MealFile.types(), extension) do
      {:ok, type} ->
        Ash.Changeset.force_change_attribute(changeset, :content_type, type)

      :error ->
        Ash.Changeset.add_error(changeset, field: :filename, message: "must be a PDF or a photo")
    end
  end
end
