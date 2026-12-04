defmodule DinnerPlans.Kitchen.Changes.NutritionInput do
  @moduledoc """
  Writes what Claude estimates a meal's nutrition from (its servings and ingredient rows) to
  `nutrition_input`. When that changes, the old estimate goes, and the `:estimate_nutrition`
  trigger makes a new one; title, notes and link edits keep it. No ingredients, no input.
  """
  use Ash.Resource.Change

  @impl true
  def change(changeset, _opts, _context) do
    rows =
      case Ash.Changeset.fetch_argument(changeset, :meal_ingredients) do
        {:ok, rows} when is_list(rows) -> rows
        _ -> saved_rows(changeset)
      end

    lines =
      for row <- rows, line = line(row), line != "", do: line

    input =
      if Enum.any?(rows, &(blank(get(&1, :heading)) == "")),
        do:
          Enum.join(
            ["Serves #{Ash.Changeset.get_attribute(changeset, :serves)}" | lines],
            "\n"
          )

    if input == changeset.data.nutrition_input do
      changeset
    else
      # Atomic, so the old estimate goes even when this copy of the meal was read before it came.
      changeset
      |> Ash.Changeset.force_change_attribute(:nutrition_input, input)
      |> Ash.Changeset.atomic_update(
        Map.new(~w(nutrition_estimated_at kcal protein_g carbs_g fat_g fiber_g)a, &{&1, nil})
      )
    end
  end

  defp saved_rows(%{action_type: :create}), do: []

  defp saved_rows(changeset) do
    changeset.data
    |> Ash.load!([meal_ingredients: :ingredient_name], lazy?: true, tenant: changeset.tenant)
    |> Map.fetch!(:meal_ingredients)
  end

  defp line(row) do
    case blank(get(row, :heading)) do
      "" ->
        Enum.join(
          [
            "-"
            | Enum.reject(
                [blank(get(row, :details)), blank(get(row, :ingredient_name))],
                &(&1 == "")
              )
          ],
          " "
        )

      heading ->
        "#{heading}:"
    end
  end

  # Rows arrive from forms with string keys, from code with atom keys, or as saved records.
  defp get(row, key), do: Map.get(row, key) || Map.get(row, to_string(key))

  defp blank(value), do: String.trim(value || "")
end
