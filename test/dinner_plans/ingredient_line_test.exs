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
          {"2", {nil, "2"}}
        ] do
      assert IngredientLine.parse(line) == expected, line
    end
  end

  test "takes every non-blank line, without bullets or list numbers" do
    text = "- 400 g mince\r\n\n• 1 onion\n▢ salt\n2. 1.5 dl milk\n  "

    assert IngredientLine.parse_all(text) == [
             {"400 g", "mince"},
             {"1", "onion"},
             {nil, "salt"},
             {"1.5 dl", "milk"}
           ]
  end
end
