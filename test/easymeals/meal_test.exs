defmodule Easymeals.MealTest do
  use Easymeals.DataCase, async: true

  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.Ingredient

  setup do
    onions =
      Ash.create!(Ingredient, %{key: "Zwiebeln", names: %{"en-GB" => "Onions"}},
        action: :import_catalog_item
      )

    %{onions: onions}
  end

  test "ingredient rows resolve to catalog items or custom ingredients, in order", %{
    onions: onions
  } do
    meal =
      Kitchen.create_meal!(%{
        title: "Bibimbap",
        ingredients: [
          %{"name" => "gochujang", "amount" => "2 tbsp"},
          %{"name" => " onions ", "amount" => ""},
          %{"name" => "", "amount" => "ignored"}
        ]
      })
      |> Ash.load!(meal_ingredients: :ingredient)

    assert [%{amount: "2 tbsp", ingredient: custom}, %{amount: nil, ingredient: %{id: onions_id}}] =
             meal.meal_ingredients

    assert custom.custom_name == "gochujang" and custom.key == nil
    assert onions_id == onions.id

    # A second meal reuses the custom ingredient rather than making another.
    Kitchen.create_meal!(%{title: "Wings", ingredients: [%{"name" => "Gochujang"}]})
    assert length(Ash.read!(Ingredient)) == 2
  end

  test "updating a meal replaces its rows" do
    meal = Kitchen.create_meal!(%{title: "Soup", ingredients: [%{"name" => "Onions"}]})
    meal = Kitchen.update_meal!(meal, %{ingredients: [%{"name" => "Leeks", "amount" => "2"}]})

    assert [%{amount: "2"}] = Ash.load!(meal, :meal_ingredients).meal_ingredients
  end

  test "links must be http(s) and blanks are dropped" do
    assert %{links: ["https://bbc.co.uk/food"]} =
             Kitchen.create_meal!(%{title: "Pie", links: ["https://bbc.co.uk/food", " "]})

    assert {:error, _} = Kitchen.create_meal(%{title: "Pie", links: ["javascript:alert(1)"]})
  end
end
