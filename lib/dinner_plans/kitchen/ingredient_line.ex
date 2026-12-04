defmodule DinnerPlans.Kitchen.IngredientLine do
  @moduledoc "Splits a line pasted from a recipe, like \"400 g mince\", into its amount and name."

  # Measures for the recipe, not the shop: dropped when a list is pasted.
  @spoons ~w(tsp tbsp teaspoon teaspoons tablespoon tablespoons pinch pinches dash dashes
             drop drops tsk msk krm tesked teskedar matsked matskedar kryddmått nypa nypor
             skvätt droppe droppar)
  @shop ~w(g kg mg ml cl dl l st klyfta klyftor paket pkt burk burkar förp skiva skivor
           knippe kruka cup cups oz lb lbs pound pounds clove cloves can cans slice slices bunch)
  # Longest first, so "teaspoons" wins over "tsp"-like prefixes.
  @units (@spoons ++ @shop) |> Enum.sort_by(&(-String.length(&1))) |> Enum.join("|")

  @number ~S"(?:\d+(?:[.,/]\d+)?\s*[½⅓⅔¼¾]?|[½⅓⅔¼¾⅛])"
  # The unit must end at a space, so "400 grated cheese" keeps "grated".
  @line Regex.compile!(
          "^(#{@number}(?:\\s*[-–]\\s*#{@number})?\\s*(?:(?:#{@units})\\.?)?)\\s+(\\S.*)$",
          "iu"
        )
  # Bullets, checkboxes and "1." list numbers; "1.5 dl" has no space after the dot.
  @bullet ~r/^(?:[-–•*·▪▢☐□◻]+|\d+[.)])\s+/u

  @doc """
  The pasted text's non-blank lines, as `{amount, name}`; amount is nil without a leading
  number, or when it's a spoonful: a meal's details are what goes to Bring!.
  """
  def parse_all(text) do
    for line <- String.split(text, ~r/\R/u),
        line = line |> String.trim() |> String.replace(@bullet, ""),
        line != "" do
      case parse(line) do
        {amount, name} when is_binary(amount) -> {unless(spoonful?(amount), do: amount), name}
        row -> row
      end
    end
  end

  @spoonful Regex.compile!(
              "^(?:#{@number}(?:\\s*[-–]\\s*#{@number})?\\s*)?(?:#{Enum.join(@spoons, "|")})\\.?$|^(?:to taste|efter smak)$",
              "iu"
            )

  @doc "Whether `amount` is measured in spoons or pinches: the recipe's business, not the shop's."
  def spoonful?(amount), do: amount =~ @spoonful

  def parse(line) do
    case Regex.run(@line, line, capture: :all_but_first) do
      [amount, name] -> {String.trim(amount), String.trim(name)}
      nil -> {nil, line}
    end
  end
end
