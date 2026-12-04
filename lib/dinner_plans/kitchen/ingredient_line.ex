defmodule DinnerPlans.Kitchen.IngredientLine do
  @moduledoc "Splits a line pasted from a recipe, like \"400 g mince\", into its amount and name."

  @units ~w(g kg mg ml cl dl l tsk msk krm st klyfta klyftor paket pkt burk burkar förp nypa
            skiva skivor knippe kruka tsp tbsp teaspoon teaspoons tablespoon tablespoons cup cups
            oz lb lbs pound pounds clove cloves can cans pinch slice slices bunch)
         |> Enum.sort_by(&(-String.length(&1)))
         |> Enum.join("|")

  @number ~S"(?:\d+(?:[.,/]\d+)?\s*[½⅓⅔¼¾]?|[½⅓⅔¼¾⅛])"
  # The unit must end at a space, so "400 grated cheese" keeps "grated".
  @line Regex.compile!(
          "^(#{@number}(?:\\s*[-–]\\s*#{@number})?\\s*(?:(?:#{@units})\\.?)?)\\s+(\\S.*)$",
          "iu"
        )
  # Bullets, checkboxes and "1." list numbers; "1.5 dl" has no space after the dot.
  @bullet ~r/^(?:[-–•*·▪▢☐□◻]+|\d+[.)])\s+/u

  @doc "The pasted text's non-blank lines, as `{amount, name}`; amount is nil without a leading number."
  def parse_all(text) do
    for line <- String.split(text, ~r/\R/u),
        line = line |> String.trim() |> String.replace(@bullet, ""),
        line != "",
        do: parse(line)
  end

  @spoonful Regex.compile!(
              "^[\\d\\s½⅓⅔¼¾⅛.,/–-]*(?:tsp|tbsp|teaspoons?|tablespoons?|tsk|msk|krm|pinch(?:es)?|nypa|dash)\\.?$",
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
