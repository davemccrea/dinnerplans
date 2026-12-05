defmodule DinnerPlans.Kitchen.Calculations.NutritionState do
  @moduledoc """
  Where a meal's nutrition estimate stands, only for a meal with ingredients: `:ready`
  with numbers; `:pending` while the job works (Claude on); `:failed` once Claude gave
  up; otherwise nil.
  """
  use Ash.Resource.Calculation

  @impl true
  def load(_query, _opts, _context), do: [:ingredient_count, :kcal, :nutrition_estimated_at]

  @impl true
  def calculate(meals, _opts, _context), do: Enum.map(meals, &state/1)

  defp state(%{ingredient_count: 0}), do: nil

  defp state(%{kcal: nil, nutrition_estimated_at: nil}),
    do: if(DinnerPlans.Claude.enabled?(), do: :pending)

  defp state(%{kcal: nil}), do: :failed
  defp state(_meal), do: :ready
end
