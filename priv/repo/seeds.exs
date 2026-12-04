# Sample data for trying the app out, added to every household that has signed in
# (accounts only come from signing in with Bring!): meals, Always add and Leave off items,
# and dinners planned over the past four weeks and this one, so the week, shopping
# list and "cooked" sorting all have something to show. Run it again safely: a meal
# whose title the household already has is skipped, the list rules are only set
# when the household has none, and only empty days get planned.
#
#     mix run priv/repo/seeds.exs

alias DinnerPlans.Accounts.Account
alias DinnerPlans.Kitchen

meals = [
  %{
    title: "Spaghetti Bolognese",
    notes: "Simmer the sauce for at least an hour.",
    meal_ingredients: [
      %{ingredient_name: "Spaghetti", details: "500 g"},
      %{heading: "Sauce"},
      %{ingredient_name: "Minced meat", details: "500 g"},
      %{ingredient_name: "Onions", details: "2"},
      %{ingredient_name: "Carrots", details: "2"},
      %{ingredient_name: "Garlic", details: "2 cloves"},
      %{ingredient_name: "Tomatoes", details: "2 tins"},
      %{ingredient_name: "Olive oil"},
      %{ingredient_name: "Parmesan"}
    ]
  },
  %{
    title: "Chicken curry",
    notes: "Naan or poppadoms on the side if anyone's hungry.",
    meal_ingredients: [
      %{ingredient_name: "Chicken", details: "600 g"},
      %{ingredient_name: "Onions", details: "1"},
      %{ingredient_name: "Garlic", details: "3 cloves"},
      %{ingredient_name: "Ginger"},
      %{ingredient_name: "Coconut milk", details: "1 tin"},
      %{ingredient_name: "Curry paste"},
      %{ingredient_name: "Rice", details: "300 g"}
    ]
  },
  %{
    title: "Vegetable soup",
    meal_ingredients: [
      %{ingredient_name: "Potatoes", details: "4"},
      %{ingredient_name: "Leeks", details: "1"},
      %{ingredient_name: "Carrots", details: "3"},
      %{ingredient_name: "Vegetable stock", details: "1 l"},
      %{ingredient_name: "Bread"}
    ]
  },
  %{
    title: "Fish tacos",
    links: ["https://example.com/fish-tacos"],
    meal_ingredients: [
      %{ingredient_name: "Fish", details: "400 g"},
      %{ingredient_name: "Tortillas", details: "8"},
      %{heading: "Toppings"},
      %{ingredient_name: "Avocado", details: "2"},
      %{ingredient_name: "Red cabbage", details: "¼"},
      %{ingredient_name: "Sour cream"},
      %{ingredient_name: "Limes", details: "2"}
    ]
  },
  %{
    title: "Pizza",
    notes: "Oven as hot as it goes. Everyone picks their own toppings.",
    meal_ingredients: [
      %{ingredient_name: "Pizza dough", details: "2"},
      %{ingredient_name: "Mozzarella", details: "2"},
      %{ingredient_name: "Tomatoes", details: "1 tin"},
      %{ingredient_name: "Ham"},
      %{ingredient_name: "Mushrooms"}
    ]
  },
  %{
    title: "Salmon with potatoes",
    meal_ingredients: [
      %{ingredient_name: "Salmon", details: "500 g"},
      %{ingredient_name: "Potatoes", details: "800 g"},
      %{ingredient_name: "Dill"},
      %{ingredient_name: "Lemon", details: "1"},
      %{ingredient_name: "Butter"}
    ]
  },
  %{
    title: "Meatballs and mash",
    notes: "Make double and freeze half.",
    meal_ingredients: [
      %{heading: "Meatballs"},
      %{ingredient_name: "Minced meat", details: "500 g"},
      %{ingredient_name: "Eggs", details: "1"},
      %{ingredient_name: "Breadcrumbs"},
      %{ingredient_name: "Onions", details: "1"},
      %{heading: "Mash"},
      %{ingredient_name: "Potatoes", details: "1 kg"},
      %{ingredient_name: "Milk", details: "2 dl"},
      %{ingredient_name: "Butter"},
      %{ingredient_name: "Lingonberry jam"}
    ]
  },
  %{
    title: "Pancakes",
    links: ["https://example.com/pancakes"],
    meal_ingredients: [
      %{ingredient_name: "Flour", details: "3 dl"},
      %{ingredient_name: "Milk", details: "6 dl"},
      %{ingredient_name: "Eggs", details: "3"},
      %{ingredient_name: "Strawberry jam"},
      %{ingredient_name: "Whipped cream"}
    ]
  },
  %{
    title: "Chili con carne",
    meal_ingredients: [
      %{ingredient_name: "Minced meat", details: "500 g"},
      %{ingredient_name: "Kidney beans", details: "2 tins"},
      %{ingredient_name: "Tomatoes", details: "2 tins"},
      %{ingredient_name: "Onions", details: "1"},
      %{ingredient_name: "Peppers", details: "2"},
      %{ingredient_name: "Chili"},
      %{ingredient_name: "Rice", details: "300 g"}
    ]
  },
  %{
    title: "Halloumi salad",
    meal_ingredients: [
      %{ingredient_name: "Halloumi", details: "2"},
      %{ingredient_name: "Lettuce", details: "1"},
      %{ingredient_name: "Cucumber", details: "1"},
      %{ingredient_name: "Cherry tomatoes", details: "250 g"},
      %{ingredient_name: "Couscous", details: "200 g"}
    ]
  },
  %{
    title: "Stir-fried noodles",
    notes: "Use whatever vegetables are left at the end of the week.",
    meal_ingredients: [
      %{ingredient_name: "Noodles", details: "250 g"},
      %{ingredient_name: "Tofu", details: "400 g"},
      %{ingredient_name: "Broccoli", details: "1"},
      %{ingredient_name: "Peppers", details: "1"},
      %{ingredient_name: "Soy sauce"},
      %{ingredient_name: "Spring onions"}
    ]
  },
  %{
    title: "Lasagne",
    meal_ingredients: [
      %{ingredient_name: "Lasagne sheets", details: "1 pack"},
      %{ingredient_name: "Minced meat", details: "500 g"},
      %{ingredient_name: "Tomatoes", details: "2 tins"},
      %{heading: "White sauce"},
      %{ingredient_name: "Butter", details: "50 g"},
      %{ingredient_name: "Flour", details: "½ dl"},
      %{ingredient_name: "Milk", details: "5 dl"},
      %{ingredient_name: "Grated cheese"}
    ]
  }
]

always_add = ["Milk", "Bread", "Eggs", "Bananas", "Coffee"]
leave_off = ["Salt", "Pepper", "Olive oil", "Flour", "Rice", "Soy sauce"]

today = Date.utc_today()
this_monday = Date.beginning_of_week(today)
# Days from four Mondays ago through this Sunday; past ones count as cooked.
days = Date.range(Date.add(this_monday, -28), Date.add(this_monday, 6))

for account <- Ash.read!(Account, authorize?: false) do
  scope = [scope: account]

  # Without the catalog every ingredient would become a custom item, and a later sync
  # would add the catalog's own "Onions" beside it.
  if Enum.any?(Kitchen.list_ingredients!(scope), & &1.key) do
    existing = MapSet.new(Kitchen.list_meals!(scope), & &1.title)

    for meal <- meals, meal.title not in existing do
      Kitchen.create_meal!(meal, scope)
      IO.puts("#{account.email}: added #{meal.title}")
    end

    if Kitchen.list_always_add!(scope) == [] and Kitchen.list_leave_off!(scope) == [] do
      Enum.each(always_add, &Kitchen.mark_always_add!(&1, scope))
      Enum.each(leave_off, &Kitchen.mark_leave_off!(&1, scope))
      IO.puts("#{account.email}: added Always add and Leave off")
    end

    meal_ids =
      for meal <- Kitchen.list_meals!(scope),
          meal.title in Enum.map(meals, & &1.title),
          do: meal.id

    planned =
      days
      |> Enum.map(&Date.beginning_of_week/1)
      |> Enum.uniq()
      |> Enum.flat_map(&Kitchen.list_week!(&1, scope))
      |> MapSet.new(& &1.date)

    for {date, i} <- Enum.with_index(days), date not in planned, meal_ids != [] do
      # Fridays out, Sundays free, the rest cycles through the meals.
      case Date.day_of_week(date) do
        5 -> Kitchen.plan_day!(date, nil, %{eating_out: true}, scope)
        7 -> :ok
        _ -> Kitchen.plan_day!(date, Enum.at(meal_ids, rem(i, length(meal_ids))), scope)
      end
    end

    IO.puts(
      "#{account.email}: planned the empty days from #{Enum.at(days, 0)} to #{Enum.at(days, -1)}"
    )
  else
    IO.puts("#{account.email}: skipped, sync Bring! in Settings first")
  end
end
