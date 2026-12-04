defmodule DinnerPlans.Kitchen.IngredientLineTest do
  use ExUnit.Case, async: true

  alias DinnerPlans.Kitchen.IngredientLine

  test "splits a leading amount and unit from the name" do
    for {line, expected} <- [
          {"400 g mince", {"400 g", "mince"}},
          {"400g mince", {"400g", "mince"}},
          {"½ tsk salt", {"½ tsk", "salt"}},
          {"2 dl grädde", {"2 dl", "grädde"}},
          {"1,5 msk. olja", {"1,5 msk.", "olja"}},
          {"1 ½ cups flour", {"1 ½ cups", "flour"}},
          {"1-2 cloves garlic", {"1-2 cloves", "garlic"}},
          {"1 egg", {"1", "egg"}},
          {"400 grated cheese", {"400", "grated cheese"}},
          {"salt and pepper", {nil, "salt and pepper"}},
          {"2", {nil, "2"}},
          {"2 matskedar socker", {"2 matskedar", "socker"}},
          {"1 kryddmått kanel", {"1 kryddmått", "kanel"}}
        ] do
      assert IngredientLine.parse(line) == expected, line
    end
  end

  test "knows a spoonful from a shop's amount" do
    for amount <- [
          "1 tbsp",
          "½ tsk",
          "1-2 msk.",
          "1 krm",
          "pinch",
          "2 Tablespoons",
          "1 nypa",
          "2 matskedar",
          "1 ½ tesked",
          "1 kryddmått",
          "1 skvätt",
          "3 drops",
          "to taste",
          "efter smak"
        ],
        do: assert(IngredientLine.spoonful?(amount), amount)

    for amount <- ["400 g", "2 dl", "1", "2 cloves", "1 burk", "2 cups", "1 tsk salt"],
        do: refute(IngredientLine.spoonful?(amount), amount)
  end

  test "takes every non-blank line, without bullets or list numbers" do
    text = "- 400 g mince\r\n\n• 1 onion\n▢ salt\n2. 1.5 dl milk\n1 msk olja\n  "

    assert IngredientLine.parse_all(text) == [
             {"400 g", "mince"},
             {"1", "onion"},
             {nil, "salt"},
             {"1.5 dl", "milk"},
             # A spoonful is the recipe's business, not the shop's.
             {nil, "olja"}
           ]
  end
end
