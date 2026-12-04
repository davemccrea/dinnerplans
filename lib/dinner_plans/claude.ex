defmodule DinnerPlans.Claude do
  @moduledoc "Asks the Claude API for a meal's ingredients and nutrition. Off unless DINNER_PLANS_ANTHROPIC_API_KEY is set."

  @schema %{
    type: "object",
    properties: %{
      ingredients: %{
        type: "array",
        items: %{
          type: "object",
          properties: %{
            details: %{type: "string"},
            name: %{type: "string"},
            category: %{type: "string"},
            icon: %{type: "string"}
          },
          required: ["details", "name", "category", "icon"],
          additionalProperties: false
        }
      }
    },
    required: ["ingredients"],
    additionalProperties: false
  }

  @per_100g ~w(kcal protein_g carbs_g fat_g fiber_g)

  # Facts only: Claude judges grams and looks up values per 100 g; the sums are ours.
  # Ordered, so each row names its ingredient before its numbers: with keys sorted, the
  # numbers came first and, without thinking, Claude sometimes wrote one row of zeros.
  @nutrition_schema %{
    type: "object",
    properties: %{
      ingredients: %{
        type: "array",
        items: %{
          type: "object",
          properties:
            Jason.OrderedObject.new(
              [name: %{type: "string"}, grams: %{type: "number"}] ++
                Enum.map(@per_100g, &{&1, %{type: "number"}})
            ),
          required: ["name", "grams" | @per_100g],
          additionalProperties: false
        }
      }
    },
    required: ["ingredients"],
    additionalProperties: false
  }

  @languages %{"sv-SE" => "Swedish", "en-GB" => "British English"}

  def enabled?, do: api_key() not in [nil, ""]

  @doc """
  The ingredients for `title` as `{amount, name, look}`, preferring the `known` names;
  `leave_off` ones get no amount. See `ingredients/5` for `bring` and the look.
  """
  def suggest_ingredients(title, known, leave_off, locale, servings, bring \\ %{}) do
    ingredients(known, leave_off, locale, bring, """
    Suggest the ingredients for this dinner: #{title}
    Where an ingredient takes an amount, give it for #{servings} servings in metric, like "500 g" or "2 dl", or a count like "2".
    """)
  end

  @doc "A recipe's pasted ingredient list as `{amount, name, look}`, like `suggest_ingredients/6`."
  def tidy_ingredients(text, known, leave_off, locale, bring \\ %{}) do
    ingredients(known, leave_off, locale, bring, """
    Turn this ingredient list, pasted from a recipe, into rows: one per ingredient, in the same order, optional ones included. Where an ingredient takes an amount, keep the recipe's quantity and unit, without words like "heaping".

    <list>
    #{text}
    </list>
    """)
  end

  defp decode_ingredients(text) do
    case JSON.decode(text || "") do
      {:ok, %{"ingredients" => rows}} ->
        {:ok,
         for(
           %{"name" => n, "details" => a} = row <- rows,
           do:
             {blank_nil(a), String.trim(n),
              %{category: blank_nil(row["category"] || ""), icon: blank_nil(row["icon"] || "")}}
         )}

      _ ->
        {:error, "Claude's answer wasn't a list"}
    end
  end

  # `bring` has Bring!'s `catalog` item names and its `categories`, in the account's language.
  # For a name in neither the catalog nor the known list, Claude picks the category it goes in
  # and the catalog item whose icon looks most like it: the row's look.
  defp ingredients(known, leave_off, locale, bring, task) do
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

    Each row also has a category and an icon, for the Bring! shopping app. Leave both blank when the name is a known ingredient or a Bring! catalog item below: Bring! already knows those.
    Otherwise give the category, exactly as written below, a shop would shelve it under: "cardamom pods" with the spices, "gochujang" with the ingredients and spices, "halloumi" with the cheese.
    And give the icon: the catalog item, exactly as written below, that looks most like it in a picture, so the shopper recognises it, like "chilli" for gochujang or "cheese" for halloumi; blank if nothing comes close.

    Bring! categories:
    #{Enum.join(Map.get(bring, :categories, []), "\n")}

    Bring! catalog items:
    #{Enum.join(Map.get(bring, :catalog, []), "\n")}
    """

    with {:ok, text} <- ask(system, task, @schema), do: decode_ingredients(text)
  end

  @doc """
  Estimated calories and grams of protein, carbs, fat and fiber per serving of a dish made from
  `input`, its ingredient rows, and `pdfs`, the recipe's PDF files, for `serves` servings.
  Claude gives each row's grams and its nutrition per 100 g; the arithmetic happens here.
  """
  def estimate_nutrition(input, serves, pdfs \\ []) do
    system = """
    You are a dietitian with a food composition table. For each ingredient row of a family's home-cooked dinner, give:
    - grams: how much of it the whole dish uses. Amounts are what the household buys for the whole dish; turn counts and volumes into grams ("1 tin" coconut milk is 400 g, "2" onions about 300 g). Where a row has no amount, use a typical amount for this dish. Use 0 for anything only listed for the shopping, like salt to taste.
    - kcal, protein_g, carbs_g, fat_g and fiber_g per 100 g of it as bought: raw meat and vegetables, dry rice and pasta.
    Don't add up or divide anything.
    """

    # The question goes in the message: given only the list, Claude answers all zeros.
    task = """
    Give the grams and nutrition per 100 g of each ingredient in this dinner.#{if pdfs != [], do: " The attached recipe PDFs say what goes in it and how much; where they and the rows below differ, go by the rows."}

    #{input}
    """

    content =
      case pdfs do
        [] ->
          task

        _ ->
          for(
            pdf <- pdfs,
            do: %{
              type: "document",
              source: %{type: "base64", media_type: "application/pdf", data: Base.encode64(pdf)}
            }
          ) ++ [%{type: "text", text: task}]
      end

    with {:ok, text} <- ask(system, content, @nutrition_schema),
         {:ok, %{"ingredients" => [_ | _] = rows}} <- JSON.decode(text || ""),
         per_serving = per_serving(rows, serves),
         # No dinner has no calories; a zero is an answer Claude didn't work out.
         true <- per_serving.kcal > 0 do
      {:ok, per_serving}
    else
      {:error, message} when is_binary(message) -> {:error, message}
      _ -> {:error, "Claude's answer wasn't nutrition"}
    end
  end

  defp per_serving(rows, serves) do
    Map.new(~w(kcal protein_g carbs_g fat_g fiber_g)a, fn key ->
      total = Enum.sum(for row <- rows, do: row["grams"] * row[to_string(key)] / 100)
      {key, round(total / serves)}
    end)
  end

  defp ask(system, task, schema) do
    body = %{
      model: "claude-opus-5-5",
      max_tokens: 16_000,
      # A refusal on a dinner is a false positive; let the API retry another model.
      fallbacks: "default",
      output_config: %{effort: "low", format: %{type: "json_schema", schema: schema}},
      system: system,
      messages: [%{role: "user", content: task}]
    }

    case Req.post(req(), url: "/v1/messages", json: body) do
      {:ok, %{status: 200, body: %{"stop_reason" => "end_turn", "content" => content}}} ->
        {:ok, Enum.find_value(content, &(&1["type"] == "text" && &1["text"]))}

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
