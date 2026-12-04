defmodule DinnerPlans.MealTest do
  use DinnerPlans.DataCase, async: true

  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.Ingredient

  setup do
    account = account_fixture()

    onions =
      Ash.create!(Ingredient, %{key: "Zwiebeln", names: %{"en-GB" => "Onions"}},
        action: :import_catalog_item,
        tenant: account.household_id
      )

    %{account: account, onions: onions}
  end

  test "ingredient rows resolve to catalog items or custom ingredients, in order", %{
    account: account,
    onions: onions
  } do
    meal =
      Kitchen.create_meal!(
        %{
          title: "Bibimbap",
          meal_ingredients: [
            %{ingredient_name: "gochujang", amount: "2 tbsp"},
            %{ingredient_name: " onions ", amount: ""}
          ]
        },
        scope: account
      )
      |> Ash.load!([meal_ingredients: :ingredient], tenant: account.household_id)

    assert [%{amount: "2 tbsp", ingredient: custom}, %{amount: nil, ingredient: %{id: onions_id}}] =
             meal.meal_ingredients

    assert custom.custom_name == "gochujang" and custom.key == nil
    assert onions_id == onions.id

    # A second meal reuses the custom ingredient rather than making another.
    Kitchen.create_meal!(%{title: "Wings", meal_ingredients: [%{ingredient_name: "Gochujang"}]},
      scope: account
    )

    assert length(Ash.read!(Ingredient, tenant: account.household_id)) == 2
  end

  test "a heading row has no ingredient, and can't be blank", %{account: account} do
    meal =
      Kitchen.create_meal!(
        %{
          title: "Tikka masala",
          meal_ingredients: [%{ingredient_name: "Chicken"}, %{heading: "Sauce"}]
        },
        scope: account
      )
      |> Ash.load!(:meal_ingredients, tenant: account.household_id)

    assert [%{heading: nil, ingredient_id: id}, %{heading: "Sauce", ingredient_id: nil}] =
             meal.meal_ingredients

    assert id

    assert {:error, _} =
             Kitchen.create_meal(%{title: "Blank", meal_ingredients: [%{heading: " "}]},
               scope: account
             )
  end

  test "updating a meal replaces its rows", %{account: account} do
    meal =
      Kitchen.create_meal!(%{title: "Soup", meal_ingredients: [%{ingredient_name: "Onions"}]},
        scope: account
      )

    meal =
      Kitchen.update_meal!(meal, %{meal_ingredients: [%{ingredient_name: "Leeks", amount: "2"}]},
        scope: account
      )

    assert [%{amount: "2"}] =
             Ash.load!(meal, :meal_ingredients, tenant: account.household_id).meal_ingredients
  end

  test "an ingredient row needs a name", %{account: account} do
    assert {:error, _} =
             Kitchen.create_meal(%{title: "Soup", meal_ingredients: [%{ingredient_name: " "}]},
               scope: account
             )
  end

  test "links must be http(s) and blanks are dropped", %{account: account} do
    assert %{links: ["https://bbc.co.uk/food"]} =
             Kitchen.create_meal!(%{title: "Pie", links: ["https://bbc.co.uk/food", " "]},
               scope: account
             )

    assert {:error, _} =
             Kitchen.create_meal(%{title: "Pie", links: ["javascript:alert(1)"]}, scope: account)
  end

  test "a file is served by its extension, and only PDFs and photos are kept", %{account: account} do
    meal = Kitchen.create_meal!(%{title: "Pie"}, scope: account)

    assert %{content_type: "image/jpeg"} =
             Kitchen.add_meal_file!(meal.id, "Pie.JPG", "jpeg", scope: account)

    assert {:error, _} = Kitchen.add_meal_file(meal.id, "pie.exe", "MZ", scope: account)
  end

  test "only planned days up to today count as cooked", %{account: account} do
    pie = Kitchen.create_meal!(%{title: "Pie"}, scope: account)
    today = Date.utc_today()
    for d <- [-30, -3, 0, 2], do: Kitchen.plan_day!(Date.add(today, d), pie.id, scope: account)

    assert %{times_cooked: 3, last_cooked_on: ^today} =
             Ash.load!(pie, [:times_cooked, :last_cooked_on], tenant: account.household_id)

    assert DinnerPlansWeb.CoreComponents.cooked_text(%{last_cooked_on: today, times_cooked: 3}) ==
             "Today · 3×"

    assert DinnerPlansWeb.CoreComponents.cooked_text(%{
             last_cooked_on: Date.add(today, -21),
             times_cooked: 1
           }) == "3 weeks ago · 1×"

    assert %{last_cooked_on: nil, times_cooked: 0} =
             Kitchen.create_meal!(%{title: "New"}, scope: account)
             |> Ash.load!([:times_cooked, :last_cooked_on], tenant: account.household_id)
  end

  test "search matches every word in the title or the ingredients", %{account: account} do
    Kitchen.create_meal!(
      %{
        title: "Green curry",
        meal_ingredients: [%{ingredient_name: "Chicken thighs"}, %{ingredient_name: "Rice"}]
      },
      scope: account
    )

    Kitchen.create_meal!(
      %{
        title: "Chicken pie",
        meal_ingredients: [%{ingredient_name: "onions"}]
      },
      scope: account
    )

    titles = &(Kitchen.search_meals!(&1, scope: account) |> Enum.map(fn meal -> meal.title end))

    assert titles.("chick") == ["Chicken pie", "Green curry"]
    assert titles.("chicken RICE") == ["Green curry"]
    assert titles.("green curry") == ["Green curry"]
    assert titles.("onion pie") == ["Chicken pie"]
    assert titles.("") == ["Chicken pie", "Green curry"]
  end

  test "search sorts by times cooked, last cooked and ingredient count", %{account: account} do
    meal = fn title, ingredients ->
      Kitchen.create_meal!(
        %{
          title: title,
          meal_ingredients: [%{heading: "Sauce"} | Enum.map(ingredients, &%{ingredient_name: &1})]
        },
        scope: account
      )
    end

    curry = meal.("Curry", ~w(Rice Chicken Coconut))
    pie = meal.("Pie", ~w(Flour))
    meal.("Soup", ~w(Leek Potato))

    for days <- [1, 2],
        do: Kitchen.plan_day!(Date.add(Date.utc_today(), -days), curry.id, scope: account)

    Kitchen.plan_day!(Date.add(Date.utc_today(), -30), pie.id, scope: account)

    titles =
      &(Kitchen.search_meals!("", %{sort: &1}, scope: account) |> Enum.map(fn m -> m.title end))

    assert titles.(:title) == ["Curry", "Pie", "Soup"]
    assert titles.(:least_cooked) == ["Soup", "Pie", "Curry"]
    assert titles.(:most_cooked) == ["Curry", "Pie", "Soup"]
    assert titles.(:longest_ago) == ["Soup", "Pie", "Curry"]
    assert titles.(:fewest_ingredients) == ["Pie", "Soup", "Curry"]
  end
end
