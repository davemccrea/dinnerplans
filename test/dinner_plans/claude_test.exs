defmodule DinnerPlans.ClaudeTest do
  use ExUnit.Case, async: true

  alias DinnerPlans.Claude

  defp tidy, do: Claude.tidy_ingredients("2 onions", [], [], "en-GB")

  test "an answer cut short is an error, not a half list" do
    Req.Test.stub(Claude, &Req.Test.json(&1, %{"stop_reason" => "max_tokens", "content" => []}))
    assert tidy() == {:error, "Claude stopped: max_tokens"}
  end

  test "a lost connection is an error" do
    Req.Test.stub(Claude, &Req.Test.transport_error(&1, :timeout))
    assert {:error, "timeout"} = tidy()
  end

  test "an answer that isn't the list is an error" do
    Req.Test.stub(Claude, fn conn ->
      Req.Test.json(conn, %{
        "stop_reason" => "end_turn",
        "content" => [%{"type" => "text", "text" => "Sorry"}]
      })
    end)

    assert tidy() == {:error, "Claude's answer wasn't a list"}
  end

  defp answer(rows) do
    Req.Test.stub(Claude, fn conn ->
      Req.Test.json(conn, %{
        "stop_reason" => "end_turn",
        "content" => [%{"type" => "text", "text" => JSON.encode!(%{ingredients: rows})}]
      })
    end)
  end

  defp per_100g(name, grams, kcal, protein_g),
    do: %{
      name: name,
      grams: grams,
      kcal: kcal,
      protein_g: protein_g,
      carbs_g: 0,
      fat_g: 0,
      fiber_g: 0
    }

  test "Claude gives grams and values per 100 g; the sums per serving are ours" do
    answer([per_100g("Chicken", 600, 120, 23), per_100g("Rice", 300, 360, 7)])

    # (720 + 1080) kcal and (138 + 21) g protein, for 4.
    assert {:ok, %{kcal: 450, protein_g: 40, fiber_g: 0}} =
             Claude.estimate_nutrition("- 600 g Chicken\n- 300 g Rice", 4)
  end

  test "a zero-calorie estimate is an error, not a meal with no calories" do
    answer([per_100g("_", 0, 0, 0)])

    assert Claude.estimate_nutrition("- 600 g Chicken", 4) ==
             {:error, "Claude's answer wasn't nutrition"}
  end
end
