# A few meals for trying the app out, added to every account that has signed in
# (accounts only come from signing in with Bring!). Run it again safely: a meal whose
# title an account already has is skipped.
#
#     mix run priv/repo/seeds.exs

alias DinnerPlans.Accounts.Account
alias DinnerPlans.Kitchen

meals = [
  %{
    title: "Spaghetti Bolognese",
    notes: "Simmer the sauce for at least an hour.",
    meal_ingredients: [
      %{ingredient_name: "Spaghetti", amount: "500 g"},
      %{ingredient_name: "Minced meat", amount: "500 g"},
      %{ingredient_name: "Onions", amount: "2"},
      %{ingredient_name: "Carrots", amount: "2"},
      %{ingredient_name: "Tomatoes", amount: "2 tins"},
      %{ingredient_name: "Parmesan"}
    ]
  },
  %{
    title: "Chicken curry",
    meal_ingredients: [
      %{ingredient_name: "Chicken", amount: "600 g"},
      %{ingredient_name: "Onions", amount: "1"},
      %{ingredient_name: "Coconut milk", amount: "1 tin"},
      %{ingredient_name: "Rice", amount: "300 g"},
      %{ingredient_name: "Curry paste"}
    ]
  },
  %{
    title: "Vegetable soup",
    meal_ingredients: [
      %{ingredient_name: "Potatoes", amount: "4"},
      %{ingredient_name: "Leeks", amount: "1"},
      %{ingredient_name: "Carrots", amount: "3"},
      %{ingredient_name: "Bread"}
    ]
  },
  %{
    title: "Fish tacos",
    links: ["https://example.com/fish-tacos"],
    meal_ingredients: [
      %{ingredient_name: "Fish", amount: "400 g"},
      %{ingredient_name: "Tortillas", amount: "8"},
      %{ingredient_name: "Avocado", amount: "2"},
      %{ingredient_name: "Limes", amount: "2"}
    ]
  },
  %{
    title: "Pizza",
    meal_ingredients: [
      %{ingredient_name: "Pizza dough", amount: "2"},
      %{ingredient_name: "Mozzarella", amount: "2"},
      %{ingredient_name: "Tomatoes", amount: "1 tin"}
    ]
  }
]

for account <- Ash.read!(Account, authorize?: false) do
  # Without the catalog every ingredient would become a custom item, and a later sync
  # would add the catalog's own "Onions" beside it.
  if Enum.any?(Kitchen.list_ingredients!(scope: account), & &1.key) do
    existing = MapSet.new(Kitchen.list_meals!(scope: account), & &1.title)

    for meal <- meals, meal.title not in existing do
      Kitchen.create_meal!(meal, scope: account)
      IO.puts("#{account.email}: added #{meal.title}")
    end
  else
    IO.puts("#{account.email}: skipped, sync Bring! in Settings first")
  end
end
