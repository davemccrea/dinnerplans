defmodule DinnerPlans.Claude do
  @moduledoc "Asks the Claude API for a meal's ingredients. Off unless ANTHROPIC_API_KEY is set."

  @schema %{
    type: "object",
    properties: %{
      ingredients: %{
        type: "array",
        items: %{
          type: "object",
          properties: %{details: %{type: "string"}, name: %{type: "string"}},
          required: ["details", "name"],
          additionalProperties: false
        }
      }
    },
    required: ["ingredients"],
    additionalProperties: false
  }

  @languages %{"sv-SE" => "Swedish", "en-GB" => "British English"}

  def enabled?, do: api_key() not in [nil, ""]

  @doc "The ingredients for `title` as `{amount, name}`, preferring the `known` names."
  def suggest_ingredients(title, known, locale, servings) do
    ingredients(known, locale, """
    Suggest the ingredients for this dinner: #{title}
    Where an ingredient takes an amount, give it for #{servings} servings in metric, like "500 g" or "2 dl", or a count like "2".
    """)
  end

  @doc "A recipe's pasted ingredient list as `{amount, name}`, preferring the `known` names."
  def tidy_ingredients(text, known, locale) do
    ingredients(known, locale, """
    Turn this ingredient list, pasted from a recipe, into rows: one per ingredient, in the same order, optional ones included. Where an ingredient takes an amount, keep the recipe's quantity and unit, without words like "heaping".

    <list>
    #{text}
    </list>
    """)
  end

  defp ingredients(known, locale, task) do
    language = Map.get(@languages, locale, "British English")

    system = """
    You write the ingredient rows of a family's dinner, for a shopping list.
    Write names in #{language}, as a shop would: just the ingredient, without preparation, notes, "(optional)" or what it's for.
    When an ingredient is in the household's known list below, use that exact name.
    The rows are for buying, not cooking (the recipe itself is kept elsewhere), so give an amount only where it helps decide how much to buy: fresh produce, meat, fish and dairy, by weight, volume or count, like "400 g" mince or "2" onions. Leave the amount empty for cupboard ingredients a household usually has, like flour, sugar, oil, vinegar, salt, spices, dried herbs, yeast and stock, and for anything "to taste".
    Write amounts short: "400 g", "2 dl", "2". Never in spoons or pinches; the amount goes to the shopping list as written.

    Known ingredients:
    #{Enum.join(known, "\n")}
    """

    body = %{
      model: "claude-opus-5-5",
      max_tokens: 16_000,
      # A refusal on a dinner is a false positive; let the API retry another model.
      fallbacks: "default",
      output_config: %{effort: "low", format: %{type: "json_schema", schema: @schema}},
      system: system,
      messages: [%{role: "user", content: task}]
    }

    case Req.post(req(), url: "/v1/messages", json: body) do
      {:ok, %{status: 200, body: %{"stop_reason" => "end_turn", "content" => content}}} ->
        text = Enum.find_value(content, &(&1["type"] == "text" && &1["text"]))

        with {:ok, %{"ingredients" => rows}} <- JSON.decode(text || "") do
          {:ok, for(%{"name" => n, "details" => a} <- rows, do: {blank_nil(a), String.trim(n)})}
        else
          _ -> {:error, "Claude's answer wasn't a list"}
        end

      {:ok, %{status: 200, body: %{"stop_reason" => reason}}} ->
        {:error, "Claude stopped: #{reason}"}

      {:ok, %{status: status}} ->
        {:error, "Claude answered #{status}"}

      {:error, exception} ->
        {:error, Exception.message(exception)}
    end
  end

  defp blank_nil(amount), do: if(String.trim(amount) == "", do: nil, else: String.trim(amount))

  defp api_key, do: Application.get_env(:dinner_plans, :anthropic_api_key)

  defp req do
    Req.new(
      [
        base_url: "https://api.anthropic.com",
        headers: [
          "x-api-key": api_key(),
          "anthropic-version": "2026-10-21",
          "anthropic-beta": "server-side-fallback-2026-07-01"
        ],
        receive_timeout: 60_000
      ] ++ Application.get_env(:dinner_plans, :claude_req_options, [])
    )
  end
end
