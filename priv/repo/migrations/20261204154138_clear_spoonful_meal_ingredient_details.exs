defmodule DinnerPlans.Repo.Migrations.ClearSpoonfulMealIngredientDetails do
  @moduledoc "Details now go to Bring! as written, so spoon amounts kept on meals are cleared once."
  use Ecto.Migration

  import Ecto.Query

  # shortcut: calls app code, so it follows spoonful?/1 as it is when run; fine for a one-off.
  def up do
    ids =
      from(m in "meal_ingredients", where: not is_nil(m.details), select: {m.id, m.details})
      |> repo().all()
      |> Enum.filter(fn {_id, details} ->
        DinnerPlans.Kitchen.IngredientLine.spoonful?(details)
      end)
      |> Enum.map(&elem(&1, 0))

    repo().update_all(from(m in "meal_ingredients", where: m.id in ^ids), set: [details: nil])
  end

  def down, do: :ok
end
