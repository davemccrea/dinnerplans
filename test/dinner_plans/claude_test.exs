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
end
