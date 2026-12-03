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
        meal_ingredients: [
          %{ingredient_name: "gochujang", amount: "2 tbsp"},
          %{ingredient_name: " onions ", amount: ""}
        ]
      })
      |> Ash.load!(meal_ingredients: :ingredient)

    assert [%{amount: "2 tbsp", ingredient: custom}, %{amount: nil, ingredient: %{id: onions_id}}] =
             meal.meal_ingredients

    assert custom.custom_name == "gochujang" and custom.key == nil
    assert onions_id == onions.id

    # A second meal reuses the custom ingredient rather than making another.
    Kitchen.create_meal!(%{title: "Wings", meal_ingredients: [%{ingredient_name: "Gochujang"}]})
    assert length(Ash.read!(Ingredient)) == 2
  end

  test "updating a meal replaces its rows" do
    meal =
      Kitchen.create_meal!(%{title: "Soup", meal_ingredients: [%{ingredient_name: "Onions"}]})

    meal =
      Kitchen.update_meal!(meal, %{meal_ingredients: [%{ingredient_name: "Leeks", amount: "2"}]})

    assert [%{amount: "2"}] = Ash.load!(meal, :meal_ingredients).meal_ingredients
  end

  test "an ingredient row needs a name" do
    assert {:error, _} =
             Kitchen.create_meal(%{title: "Soup", meal_ingredients: [%{ingredient_name: " "}]})
  end

  test "links must be http(s) and blanks are dropped" do
    assert %{links: ["https://bbc.co.uk/food"]} =
             Kitchen.create_meal!(%{title: "Pie", links: ["https://bbc.co.uk/food", " "]})

    assert {:error, _} = Kitchen.create_meal(%{title: "Pie", links: ["javascript:alert(1)"]})
  end

  test "a file is served by its extension, and only PDFs and photos are kept" do
    meal = Kitchen.create_meal!(%{title: "Pie"})

    assert %{content_type: "image/jpeg"} = Kitchen.add_meal_file!(meal.id, "Pie.JPG", "jpeg")
    assert {:error, _} = Kitchen.add_meal_file(meal.id, "pie.exe", "MZ")
  end

  test "only planned days up to today count as cooked" do
    pie = Kitchen.create_meal!(%{title: "Pie"})
    today = Date.utc_today()
    for d <- [-30, -3, 0, 2], do: Kitchen.plan_day!(Date.add(today, d), pie.id)

    assert %{times_cooked: 3, last_cooked_on: ^today} =
             Ash.load!(pie, [:times_cooked, :last_cooked_on])

    assert EasymealsWeb.CoreComponents.cooked_text(%{last_cooked_on: today, times_cooked: 3}) ==
             "Today · 3×"

    assert EasymealsWeb.CoreComponents.cooked_text(%{
             last_cooked_on: Date.add(today, -21),
             times_cooked: 1
           }) == "3 weeks ago · 1×"

    assert %{last_cooked_on: nil, times_cooked: 0} =
             Kitchen.create_meal!(%{title: "New"}) |> Ash.load!([:times_cooked, :last_cooked_on])
  end

  test "search matches every word in the title or the ingredients" do
    Kitchen.create_meal!(%{
      title: "Green curry",
      meal_ingredients: [%{ingredient_name: "Chicken thighs"}, %{ingredient_name: "Rice"}]
    })

    Kitchen.create_meal!(%{
      title: "Chicken pie",
      meal_ingredients: [%{ingredient_name: "onions"}]
    })

    titles = &(Kitchen.search_meals!(&1) |> Enum.map(fn meal -> meal.title end))

    assert titles.("chick") == ["Chicken pie", "Green curry"]
    assert titles.("chicken RICE") == ["Green curry"]
    assert titles.("green curry") == ["Green curry"]
    assert titles.("onion pie") == ["Chicken pie"]
    assert titles.("") == ["Chicken pie", "Green curry"]
  end
end
