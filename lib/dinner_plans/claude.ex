defmodule DinnerPlans.Claude do
  @moduledoc "Asks the Claude API for a meal's ingredients. Off unless DINNER_PLANS_ANTHROPIC_API_KEY is set."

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

  @doc "The ingredients for `title` as `{amount, name}`, preferring the `known` names; `leave_off` ones get no amount."
  def suggest_ingredients(title, known, leave_off, locale, servings) do
    ingredients(known, leave_off, locale, """
    Suggest the ingredients for this dinner: #{title}
    Where an ingredient takes an amount, give it for #{servings} servings in metric, like "500 g" or "2 dl", or a count like "2".
    """)
  end

  @doc "A recipe's pasted ingredient list as `{amount, name}`, preferring the `known` names; `leave_off` ones get no amount."
  def tidy_ingredients(text, known, leave_off, locale) do
    ingredients(known, leave_off, locale, """
    Turn this ingredient list, pasted from a recipe, into rows: one per ingredient, in the same order, optional ones included. Where an ingredient takes an amount, keep the recipe's quantity and unit, without words like "heaping".
    Write each spice, like cumin or paprika, as its own row named "Spices" (in Swedish "Kryddor") with the spice's name, like "cumin", as its details.

    <list>
    #{text}
    </list>
    """)
  end

  defp decode_ingredients(text) do
    case JSON.decode(text || "") do
      {:ok, %{"ingredients" => rows}} ->
        {:ok, for(%{"name" => n, "details" => a} <- rows, do: {blank_nil(a), String.trim(n)})}

      _ ->
        {:error, "Claude's answer wasn't a list"}
    end
  end

  defp ingredients(known, leave_off, locale, task) do
    language = Map.get(@languages, locale, "British English")

    system = """
    You write the ingredient rows of a family's dinner, for a shopping list.
    Write names in #{language}, as a shop would: just the ingredient, without preparation, notes, "(optional)" or what it's for.
    When an ingredient is in the household's known list below, use that exact name.
    Each row has a name and details: what the shopper needs to know beyond the name, usually the amount, or blank.
    The details go to the shopping list as written, so give one only for what the household most likely has to buy this week: fresh produce, meat, fish and dairy, by weight, volume or count, like "500 g" mince or "2" onions.
    Assume the household already has what it leaves off the shopping list (listed below) and everyday cupboard ingredients like flour, sugar, oil, vinegar, salt, spices, dried herbs, yeast and stock: list those without an amount, so "sugar", never "2 tbsp" sugar. Leave out anything "to taste" from the amount too.
    Write amounts short: "500 g", "2 dl", "2". Never in spoons or pinches.

    Known ingredients:
    #{Enum.join(known, "\n")}

    Left off the shopping list (usually at home):
    #{Enum.join(leave_off, "\n")}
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
        content
        |> Enum.find_value(&(&1["type"] == "text" && &1["text"]))
        |> decode_ingredients()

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
