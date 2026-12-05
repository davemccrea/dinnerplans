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
            %{ingredient_name: "gochujang", details: "2 tbsp"},
            %{ingredient_name: " onions ", details: ""}
          ]
        },
        scope: account
      )
      |> Ash.load!([meal_ingredients: :ingredient], tenant: account.household_id)

    assert [
             %{details: "2 tbsp", ingredient: custom},
             %{details: nil, ingredient: %{id: onions_id}}
           ] =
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
      Kitchen.update_meal!(meal, %{meal_ingredients: [%{ingredient_name: "Leeks", details: "2"}]},
        scope: account
      )

    assert [%{details: "2"}] =
             Ash.load!(meal, :meal_ingredients, tenant: account.household_id).meal_ingredients
  end

  test "Claude estimates nutrition after a save, and again only when ingredients or serves change",
       %{account: account} do
    test = self()

    Req.Test.stub(DinnerPlans.Claude, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      [_question, input] = String.split(hd(JSON.decode!(body)["messages"])["content"], "\n\n")
      send(test, {:asked, String.trim(input)})
      # The whole dish: 2448 kcal and 18 g fiber.
      row = %{
        name: "Soup",
        grams: 1000,
        kcal: 244.8,
        protein_g: 7,
        carbs_g: 6,
        fat_g: 2,
        fiber_g: 1.8
      }

      Req.Test.json(conn, %{
        "stop_reason" => "end_turn",
        "content" => [%{"type" => "text", "text" => JSON.encode!(%{ingredients: [row]})}]
      })
    end)

    estimate = fn meal ->
      Oban.drain_queue(queue: :default)
      Kitchen.get_meal!(meal.id, scope: account)
    end

    meal =
      Kitchen.create_meal!(
        %{
          title: "Soup",
          serves: 2,
          meal_ingredients: [
            %{heading: "Base"},
            %{ingredient_name: "Onions", details: "2"},
            %{ingredient_name: "Stock"}
          ]
        },
        scope: account
      )

    assert %{kcal: 1224, fiber_g: 9} = estimate.(meal)
    assert_received {:asked, "Base:\n- 2 Onions\n- Stock"}

    Kitchen.update_meal!(meal, %{title: "Onion soup"}, scope: account)
    assert %{kcal: 1224} = estimate.(meal)
    refute_received {:asked, _}

    assert %{kcal: nil} = Kitchen.update_meal!(meal, %{serves: 4}, scope: account)
    assert %{kcal: 612} = estimate.(meal)
    assert_received {:asked, _}

    # Meals from before estimates have no input yet; the hourly run makes both.
    DinnerPlans.Repo.query!(
      "UPDATE meals SET nutrition_input = NULL, nutrition_estimated_at = NULL, kcal = NULL"
    )

    AshOban.Test.schedule_and_run_triggers(DinnerPlans.Kitchen.Meal, scheduled_actions?: false)
    assert %{kcal: 612} = Kitchen.get_meal!(meal.id, scope: account)
    assert_received {:asked, _}

    # No ingredients, nothing to ask.
    meal = Kitchen.create_meal!(%{title: "Takeaway"}, scope: account)
    assert %{kcal: nil, nutrition_estimated_at: %DateTime{}} = estimate.(meal)
    refute_received {:asked, _}
  end

  test "Claude reads a meal's recipe PDFs for its nutrition, again when one comes or goes",
       %{account: account} do
    test = self()

    Req.Test.stub(DinnerPlans.Claude, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      content = hd(JSON.decode!(body)["messages"])["content"]

      send(
        test,
        {:documents, for(%{"type" => "document"} = d <- content, do: d["source"]["data"])}
      )

      row = %{name: "Pie", grams: 1000, kcal: 200, protein_g: 0, carbs_g: 0, fat_g: 0, fiber_g: 0}

      Req.Test.json(conn, %{
        "stop_reason" => "end_turn",
        "content" => [%{"type" => "text", "text" => JSON.encode!(%{ingredients: [row]})}]
      })
    end)

    estimate = fn meal ->
      Oban.drain_queue(queue: :default)
      Kitchen.get_meal!(meal.id, scope: account)
    end

    meal = Kitchen.create_meal!(%{title: "Pie", serves: 4}, scope: account)
    assert %{kcal: nil} = estimate.(meal)

    # Photos aren't read; a PDF on its own is enough to ask.
    Kitchen.add_meal_file!(meal.id, "pie.jpg", "jpeg", scope: account)
    pdf = Kitchen.add_meal_file!(meal.id, "pie.pdf", "%PDF", scope: account)
    assert %{kcal: 500} = estimate.(meal)
    assert_received {:documents, [encoded]}
    assert Base.decode64!(encoded) == "%PDF"

    Kitchen.destroy_meal_file!(pdf, scope: account)
    assert %{kcal: nil, nutrition_estimated_at: %DateTime{}} = estimate.(meal)
  end

  test "a meal's nutrition state: pending, ready or failed, and none without ingredients",
       %{account: account} do
    state = fn meal -> Ash.load!(meal, :nutrition_state, scope: account).nutrition_state end

    assert state.(Kitchen.create_meal!(%{title: "Takeaway"}, scope: account)) == nil

    meal =
      Kitchen.create_meal!(%{title: "Soup", meal_ingredients: [%{ingredient_name: "Onions"}]},
        scope: account
      )

    assert state.(meal) == :pending

    failed = Ash.update!(meal, %{}, action: :give_up_nutrition, scope: account)
    assert state.(failed) == :failed

    ready = Ash.Seed.update!(meal, %{kcal: 300})
    assert state.(ready) == :ready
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
    today = DinnerPlans.Accounts.today(account)
    for d <- [-30, -3, 0, 2], do: Kitchen.plan_day!(Date.add(today, d), pie.id, scope: account)

    assert %{times_cooked: 3, last_cooked_on: ^today} =
             Ash.load!(pie, cooked(today), scope: account)

    assert %{last_cooked_on: nil, times_cooked: 0} =
             Kitchen.create_meal!(%{title: "New"}, scope: account)
             |> Ash.load!(cooked(today), scope: account)
  end

  test "today for cooked counts is the account's, not the server's", %{account: account} do
    # UTC+14 or UTC-11: whichever is on a different date from UTC right now.
    zone =
      Enum.find(
        ["Pacific/Kiritimati", "Pacific/Pago_Pago"],
        &(DateTime.to_date(DateTime.now!(&1)) != Date.utc_today())
      )

    account = DinnerPlans.Accounts.set_account_time_zone!(account, zone)
    today = DinnerPlans.Accounts.today(account)
    pie = Kitchen.create_meal!(%{title: "Pie"}, scope: account)
    # Ahead of UTC, today is missed by a UTC clock; behind it, tomorrow is counted.
    for d <- [0, 1], do: Kitchen.plan_day!(Date.add(today, d), pie.id, scope: account)

    assert %{times_cooked: 1, last_cooked_on: ^today} =
             Ash.load!(pie, cooked(today), scope: account)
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
      &(Kitchen.search_meals!("", %{sort: &1, order: &2, today: Date.utc_today()}, scope: account)
        |> Enum.map(fn m -> m.title end))

    assert titles.(:title, :asc) == ["Curry", "Pie", "Soup"]
    assert titles.(:title, :desc) == ["Soup", "Pie", "Curry"]
    assert titles.(:times_cooked, :asc) == ["Soup", "Pie", "Curry"]
    assert titles.(:times_cooked, :desc) == ["Curry", "Pie", "Soup"]
    assert titles.(:last_cooked_on, :asc) == ["Soup", "Pie", "Curry"]
    assert titles.(:last_cooked_on, :desc) == ["Curry", "Pie", "Soup"]
    assert titles.(:ingredient_count, :asc) == ["Pie", "Soup", "Curry"]
    assert titles.(:ingredient_count, :desc) == ["Curry", "Soup", "Pie"]
  end

  defp cooked(today), do: [times_cooked: %{today: today}, last_cooked_on: %{today: today}]
end
