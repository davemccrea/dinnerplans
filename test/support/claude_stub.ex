defmodule DinnerPlans.ClaudeStub do
  @moduledoc """
  Stands in for the Claude API in tests: answers ingredient rows, or fails with a status.
  Sends `{:claude, request_body}` to the test process for each request.
  """

  @doc ~s(Answers `rows`, like `[%{details: "2", name: "lök"}]`, or an error `status`.)
  def stub(rows) when is_list(rows), do: stub(&Req.Test.json(&1, answer(%{ingredients: rows})))
  def stub(status) when is_integer(status), do: stub(&Plug.Conn.send_resp(&1, status, "failed"))

  def stub(respond) when is_function(respond, 1) do
    test = self()

    Req.Test.stub(DinnerPlans.Claude, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test, {:claude, JSON.decode!(body)})
      respond.(conn)
    end)
  end

  defp answer(json) do
    %{
      "stop_reason" => "end_turn",
      "content" => [
        %{"type" => "thinking", "thinking" => ""},
        %{"type" => "text", "text" => JSON.encode!(json)}
      ]
    }
  end
end
