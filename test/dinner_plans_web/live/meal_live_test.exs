defmodule DinnerPlansWeb.MealLiveTest do
  use DinnerPlansWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.Ingredient

  setup :sign_in

  setup %{account: account} do
    Ash.create!(Ingredient, %{key: "Zwiebeln", names: %{"en-GB" => "Onions", "sv-SE" => "Lök"}},
      action: :import_catalog_item,
      tenant: account.household_id
    )

    Kitchen.create_meal!(%{title: "Old", meal_ingredients: [%{ingredient_name: "Gochujang"}]},
      scope: account
    )

    :ok
  end

  test "removes ingredient rows and links before saving", %{account: account, conn: conn} do
    [meal] = Kitchen.list_meals!(scope: account)

    meal =
      Kitchen.update_meal!(meal, %{links: ["https://a.example", "https://b.example"]},
        scope: account
      )

    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}/edit")
    # Saved, but still not in Bring!'s catalog.
    assert has_element?(view, "#ingredient-0 .badge", "custom")

    view |> element(~s(#ingredient-0 button[aria-label="Remove"])) |> render_click()
    view |> element("#link-0 button") |> render_click()

    refute has_element?(view, ~s(#ingredient-0-name[value="Gochujang"]))
    assert has_element?(view, ~s(#link-0-url[value="https://b.example"]))

    {:ok, _show, _html} =
      view |> form("#meal-form") |> render_submit() |> follow_redirect(conn)

    meal = Kitchen.get_meal!(meal.id, load: :meal_ingredients, scope: account)
    assert meal.meal_ingredients == []
    assert meal.links == ["https://b.example"]
  end

  test "renames a row's ingredient", %{account: account, conn: conn} do
    [meal] = Kitchen.list_meals!(scope: account)
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}/edit")

    view
    |> form("#meal-form", %{
      "meal" => %{"meal_ingredients" => %{"0" => %{"ingredient_name" => "Onions"}}}
    })
    |> render_change()

    refute has_element?(view, "#ingredient-0 .badge", "custom")

    {:ok, _show, _html} =
      view |> form("#meal-form") |> render_submit() |> follow_redirect(conn)

    meal = Kitchen.get_meal!(meal.id, load: [meal_ingredients: :ingredient_name], scope: account)
    assert [%{ingredient_name: "Onions"}] = meal.meal_ingredients
  end

  test "marks a row's ingredient as had at home, and back", %{account: account, conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/meals/new")
    view |> element("#ingredient-rows") |> render_hook("add_ingredient", %{name: "Onions"})

    view |> element("#ingredient-0-leave-off") |> render_click()
    assert has_element?(view, ~s(#ingredient-0-leave-off[aria-pressed="true"]))
    assert [%{name: "Onions"}] = Kitchen.list_leave_off!(load: :name, scope: account)

    view |> element("#ingredient-0-leave-off") |> render_click()
    assert has_element?(view, ~s(#ingredient-0-leave-off[aria-pressed="false"]))
    assert Kitchen.list_leave_off!(scope: account) == []
  end

  test "gives a custom ingredient a catalog item's icon and a Bring! category", %{
    account: account,
    conn: conn
  } do
    Ash.create!(
      Ingredient,
      %{
        key: "Ingwer",
        names: %{"en-GB" => "Ginger", "sv-SE" => "Ingefära"},
        section_key: "Zutaten & Gewürze",
        section_names: %{"en-GB" => "Ingredients & Spices", "sv-SE" => "Ingredienser & kryddor"},
        section_position: 4
      },
      action: :import_catalog_item,
      tenant: account.household_id
    )

    # Only in the Swedish catalog: its section has no English name, but the section still has one.
    Ash.create!(
      Ingredient,
      %{
        key: "Kardemumma",
        names: %{"sv-SE" => "Kardemumma"},
        section_key: "Zutaten & Gewürze",
        section_names: %{"sv-SE" => "Ingredienser & kryddor"},
        section_position: 4
      },
      action: :import_catalog_item,
      tenant: account.household_id
    )

    [meal] = Kitchen.list_meals!(scope: account)
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}/edit")

    view |> element("#ingredient-0-look") |> render_click()

    assert has_element?(
             view,
             ~s(#look-section option[value="Zutaten & Gewürze"]),
             "Ingredients & Spices"
           )

    assert has_element?(view, "#ingredient-look-title", "Gochujang in Bring!")

    view |> form("#look-form", %{section: "Zutaten & Gewürze", q: "ingef"}) |> render_change()
    view |> element("#look-icon-Ingwer") |> render_click()
    assert has_element?(view, "#look-icon", "Icon of Ginger")

    view |> element("#look-done") |> render_click()
    refute has_element?(view, "#ingredient-look")
    assert has_element?(view, "#ingredient-0-look", "Ingredients & Spices")

    gochujang = Kitchen.find_ingredient_by_name!("Gochujang", scope: account)
    assert {gochujang.icon_key, gochujang.section_key} == {"Ingwer", "Zutaten & Gewürze"}
    assert gochujang.section_position == 4
  end

  test "adds ingredients from the add box and fixes a close new name", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/meals/new")
    add = &(view |> element("#ingredient-rows") |> render_hook("add_ingredient", %{name: &1}))

    add.("Onoins")
    assert view |> element("#ingredient-0-suggestion") |> render() =~ "Did you mean Onions?"
    assert has_element?(view, "#ingredient-0", "custom")

    view |> element("#ingredient-0-suggestion button") |> render_click()
    assert has_element?(view, ~s(#ingredient-0-name[value="Onions"]))
    refute has_element?(view, "#ingredient-0-suggestion")
    refute has_element?(view, "#ingredient-0 .badge")

    # A blank name is nothing; the same name again is a second row, still suggested.
    add.(" ")
    refute has_element?(view, "#ingredient-1")
    view |> form("#meal-form", new_ingredient: "oni") |> render_change()
    assert has_element?(view, ~s(#ingredient-suggestions [data-suggestion="Onions"]))
    add.("Onions")
    assert has_element?(view, ~s(#ingredient-1-name[value="Onions"]))

    add.("Garlic powder")
    refute has_element?(view, "#ingredient-2-suggestion")
  end

  test "sorts rows by Bring!'s sections within each heading, custom ones last", %{
    account: account,
    conn: conn
  } do
    for {key, name, position} <- [{"Zwiebeln", "Onions", 0}, {"Milch", "Milk", 2}] do
      Ash.create!(
        Ingredient,
        %{key: key, names: %{"en-GB" => name}, section_position: position},
        action: :import_catalog_item,
        tenant: account.household_id
      )
    end

    {:ok, view, _html} = live(conn, ~p"/meals/new")
    rows = element(view, "#ingredient-rows")
    refute has_element?(view, "#sort-by-section")

    for name <- ["Chicken", "Milk", "Onions"],
        do: render_hook(rows, "add_ingredient", %{name: name})

    render_hook(rows, "add_heading", %{name: "Sauce"})
    for name <- ["Tomatoes", "milk"], do: render_hook(rows, "add_ingredient", %{name: name})

    view |> element("#sort-by-section") |> render_click()

    for {name, i} <- Enum.with_index(["Onions", "Milk", "Chicken", "Sauce", "Milk", "Tomatoes"]) do
      field = if name == "Sauce", do: "heading", else: "name"
      assert has_element?(view, ~s(#ingredient-#{i}-#{field}[value="#{name}"]))
    end
  end

  test "adds a heading and reorders rows before saving", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/meals/new")
    rows = element(view, "#ingredient-rows")
    render_hook(rows, "add_ingredient", %{name: "Chicken"})
    render_hook(rows, "add_ingredient", %{name: "Onions"})
    view |> form("#meal-form", new_ingredient: "Sauce") |> render_change()
    assert has_element?(view, "#add-heading")
    render_hook(rows, "add_heading", %{name: "Sauce"})
    assert has_element?(view, ~s(#ingredient-2-heading[value="Sauce"]))

    # Drag the heading above Onions.
    render_hook(rows, "reorder", %{order: [0, 2, 1]})
    assert has_element?(view, ~s(#ingredient-1-heading[value="Sauce"]))
    assert has_element?(view, ~s(#ingredient-2-name[value="Onions"]))

    view |> form("#meal-form", meal: %{title: "Tikka masala"}) |> render_submit()
    {path, _flash} = assert_redirect(view)
    {:ok, show, _html} = live(conn, path)

    assert show |> element("#meal-ingredients") |> render() =~
             ~r/Chicken.*Sauce.*Onions/s
  end

  test "pastes a recipe's list as plain rows when Claude can't tidy it", %{conn: conn} do
    Req.Test.stub(DinnerPlans.Claude, &Plug.Conn.send_resp(&1, 529, "overloaded"))
    {:ok, view, _html} = live(conn, ~p"/meals/new")
    Req.Test.allow(DinnerPlans.Claude, self(), view.pid)

    view
    |> element("#ingredient-rows")
    |> render_hook("paste_ingredients", %{text: "- 2 lök\n\n400 g mince\nsalt"})

    render_async(view)
    refute has_element?(view, "#tidying")

    assert has_element?(view, ~s(#ingredient-0-name[value="Onions"]))
    assert has_element?(view, ~s(#ingredient-0-details[value="2"]))
    assert has_element?(view, ~s(#ingredient-1-name[value="mince"]))
    assert has_element?(view, ~s(#ingredient-1-details[value="400 g"]))
    assert has_element?(view, ~s(#ingredient-2-name[value="salt"]))
    refute has_element?(view, "#ingredient-3")
  end

  test "tidies a pasted recipe's list with Claude", %{conn: conn} do
    test = self()

    Req.Test.stub(DinnerPlans.Claude, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test, {:claude, JSON.decode!(body)})

      answer =
        ~s({"ingredients": [{"details": "1", "name": "lök"}, {"details": "½ tsp", "name": "Anise seeds"}]})

      Req.Test.json(conn, claude_answer(answer))
    end)

    {:ok, view, _html} = live(conn, ~p"/meals/new")
    Req.Test.allow(DinnerPlans.Claude, self(), view.pid)
    assert has_element?(view, "#paste-hint")
    pasted = "- 1 onion, finely chopped\n- Heaping ½ teaspoon anise seeds (optional)"
    view |> element("#ingredient-rows") |> render_hook("paste_ingredients", %{text: pasted})
    render_async(view)

    assert_received {:claude, %{"messages" => [%{"content" => content}]}}
    assert content =~ pasted
    assert has_element?(view, ~s(#ingredient-0-name[value="Onions"]))
    assert has_element?(view, ~s(#ingredient-1-name[value="Anise seeds"]))
    assert has_element?(view, ~s(#ingredient-1-details[value="½ tsp"]))
    refute has_element?(view, "#paste-hint")
  end

  test "Claude's category and icon for a new name go on its custom ingredient", %{
    account: account,
    conn: conn
  } do
    Ash.create!(
      Ingredient,
      %{
        key: "Ingwer",
        names: %{"en-GB" => "Ginger"},
        section_key: "Zutaten & Gewürze",
        section_names: %{"en-GB" => "Ingredients & Spices"},
        section_position: 4
      },
      action: :import_catalog_item,
      tenant: account.household_id
    )

    test = self()

    Req.Test.stub(DinnerPlans.Claude, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test, {:claude, JSON.decode!(body)})

      rows = [
        %{details: "", name: "Galangal", category: "Ingredients & Spices", icon: "ginger"},
        # Made up: not Bring!'s, so nothing is saved.
        %{details: "", name: "Sumac", category: "Exotic", icon: "Sumac"},
        # Known already: keeps the look it has.
        %{details: "", name: "Gochujang", category: "Ingredients & Spices", icon: "Ginger"}
      ]

      Req.Test.json(conn, claude_answer(JSON.encode!(%{ingredients: rows})))
    end)

    {:ok, view, _html} = live(conn, ~p"/meals/new")
    Req.Test.allow(DinnerPlans.Claude, self(), view.pid)
    pasted = "1 tbsp galangal\n1 tsp sumac\n2 tbsp gochujang"
    view |> element("#ingredient-rows") |> render_hook("paste_ingredients", %{text: pasted})
    render_async(view)

    assert_received {:claude, %{"system" => system}}
    assert system =~ ~r/Bring! categories:\nIngredients & Spices/
    assert system =~ ~r/Bring! catalog items:\n.*Ginger/s

    galangal = Kitchen.find_ingredient_by_name!("Galangal", scope: account)
    assert {galangal.icon_key, galangal.section_key} == {"Ingwer", "Zutaten & Gewürze"}
    assert has_element?(view, "#ingredient-0-look", "Ingredients & Spices")

    refute Kitchen.find_ingredient_by_name!("Sumac", scope: account)
    assert %{icon_key: nil} = Kitchen.find_ingredient_by_name!("Gochujang", scope: account)
  end

  test "suggests ingredients for a new meal's title with Claude", %{account: account, conn: conn} do
    test = self()
    Kitchen.mark_leave_off!("Sugar", scope: account)

    Req.Test.stub(DinnerPlans.Claude, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test, {:claude, JSON.decode!(body)})

      answer =
        ~s({"ingredients": [{"details": "2", "name": "lök"}, {"details": "", "name": "salt"}]})

      Req.Test.json(conn, claude_answer(answer))
    end)

    {:ok, view, _html} = live(conn, ~p"/meals/new")
    Req.Test.allow(DinnerPlans.Claude, self(), view.pid)
    refute has_element?(view, "#suggest-ingredients")

    view |> form("#meal-form", meal: %{title: "Soup"}) |> render_change()
    view |> element("#suggest-ingredients") |> render_click()
    render_async(view)

    assert_received {:claude, %{"messages" => [%{"content" => content}], "system" => system}}
    assert content =~ "dinner: Soup"
    assert content =~ "for 4 servings"

    assert system =~ "Onions"
    # Left-off ingredients are named so Claude leaves their amount off.
    assert system =~ ~r/Left off.*\n\s*Sugar/
    assert has_element?(view, ~s(#ingredient-0-name[value="Onions"]))
    assert has_element?(view, ~s(#ingredient-0-details[value="2"]))
    assert has_element?(view, ~s(#ingredient-1-name[value="salt"]))
    refute has_element?(view, "#suggest-ingredients")
  end

  test "says so when Claude can't suggest ingredients", %{conn: conn} do
    Req.Test.stub(DinnerPlans.Claude, &Plug.Conn.send_resp(&1, 529, "overloaded"))
    {:ok, view, _html} = live(conn, ~p"/meals/new?title=Soup")
    Req.Test.allow(DinnerPlans.Claude, self(), view.pid)

    view |> element("#suggest-ingredients") |> render_click()
    assert render_async(view) =~ "suggest ingredients, try again"
    refute has_element?(view, "#ingredient-0")
  end

  test "creates a meal with ingredients, a link and a file, then deletes it", %{
    account: account,
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/meals/new")

    # Catalog and custom ingredients are suggested as you type, matching anywhere.
    view |> form("#meal-form", new_ingredient: "on") |> render_change()
    assert has_element?(view, ~s(#ingredient-suggestions [data-suggestion="Onions"]))
    view |> form("#meal-form", new_ingredient: "chuj") |> render_change()
    assert has_element?(view, ~s(#ingredient-suggestions [data-suggestion="Gochujang"]))
    refute has_element?(view, ~s([data-suggestion="Onions"]))
    # The other language's name finds it too, shown in the account's.
    view |> form("#meal-form", new_ingredient: "lö") |> render_change()
    assert has_element?(view, ~s(#ingredient-suggestions [data-suggestion="Onions"]))

    view |> element("#ingredient-rows") |> render_hook("add_ingredient", %{name: "lök"})
    assert has_element?(view, ~s(#ingredient-0-name[value="Onions"]))

    view
    |> form("#meal-form",
      meal: %{
        title: "Soup",
        meal_ingredients: %{"0" => %{details: "2"}},
        links: ["https://www.bbc.co.uk/food/soup"]
      }
    )
    |> render_change()

    # The submit below also sends the new blank link row.
    assert has_element?(view, "#link-1-url")

    file =
      file_input(view, "#meal-form", :files, [
        %{name: "recipe.pdf", content: "%PDF-1.4 soup", type: "application/pdf"}
      ])

    render_upload(file, "recipe.pdf")

    {:ok, show, _html} =
      view
      |> form("#meal-form",
        meal: %{
          title: "Soup",
          meal_ingredients: %{"0" => %{details: "2"}},
          links: ["https://www.bbc.co.uk/food/soup"]
        },
        # Typed in the add box but not added: still saved.
        new_ingredient: "Gochujang"
      )
      |> render_submit()
      |> follow_redirect(conn)

    assert has_element?(show, "#meal-ingredients", "Onions")
    assert has_element?(show, "#meal-ingredients", "2")
    assert has_element?(show, "#meal-ingredients", "Gochujang")
    assert has_element?(show, "#meal-links a[target=_blank]", "www.bbc.co.uk")
    assert has_element?(show, "#meal-files a[target=_blank]", "recipe.pdf")

    [file] = Ash.read!(Kitchen.MealFile, tenant: account.household_id)
    file_conn = get(conn, ~p"/files/#{file.id}")
    assert file_conn.resp_body == "%PDF-1.4 soup"
    assert get_resp_header(file_conn, "content-type") == ["application/pdf"]

    {:ok, _index, _html} =
      show |> element("#delete-meal") |> render_click() |> follow_redirect(conn, ~p"/meals")

    assert Ash.read!(Kitchen.MealFile, tenant: account.household_id) == []
  end

  test "editing keeps rows and shows a bad link's error", %{account: account, conn: conn} do
    [meal] = Kitchen.list_meals!(scope: account)
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}/edit")

    assert has_element?(view, ~s(#ingredient-0-name[value="Gochujang"]))
    refute has_element?(view, "#ingredient-1")

    view
    |> form("#meal-form", meal: %{title: "Old", links: ["javascript:alert(1)"]})
    |> render_submit()

    assert has_element?(view, "#meal-error")
  end

  test "leaves validation to Ash, which shows a blank title's error", %{
    account: account,
    conn: conn
  } do
    [meal] = Kitchen.list_meals!(scope: account)
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}/edit")

    assert has_element?(view, "#meal-form[novalidate]")

    view |> form("#meal-form", meal: %{title: ""}) |> render_submit()

    assert has_element?(view, "#meal-form p.text-error", "is required")
    refute has_element?(view, "#meal-error")

    view |> element("#ingredient-rows") |> render_hook("add_heading", %{"name" => " "})
    view |> form("#meal-form", meal: %{title: "Old"}) |> render_submit()

    assert has_element?(view, "#meal-error", "a heading can't be blank")
  end

  test "saves notes and shows them on the meal", %{account: account, conn: conn} do
    [meal] = Kitchen.list_meals!(scope: account)
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}/edit")

    view
    |> form("#meal-form", meal: %{notes: "Freezes well"})
    |> render_submit()

    {:ok, view, html} = live(conn, ~p"/meals/#{meal}")
    assert html =~ "Freezes well"

    assert {:error, {:live_redirect, %{to: "/meals"}}} =
             view |> element("#back-to-meals") |> render_click()
  end

  test "a new meal serves the household's size, and shows Claude's estimate as one", %{
    account: account,
    conn: conn
  } do
    DinnerPlans.Accounts.set_servings!(
      DinnerPlans.Accounts.get_household!(account.household_id),
      2
    )

    {:ok, view, _html} = live(conn, ~p"/meals/new")
    assert has_element?(view, ~s(#meal-serves[value="2"]))

    [meal] = Kitchen.list_meals!(scope: account)

    # Saved with ingredients, so the job is on its way; opening the meal starts another, in
    # case it's an older meal still waiting for the hourly run.
    DinnerPlans.Repo.delete_all(Oban.Job)
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}")
    assert has_element?(view, "#meal-nutrition-pending")
    assert has_element?(view, "#meal-nutrition", "Claude is estimating")

    assert [%{args: %{"primary_key" => %{"id" => id}}}] = DinnerPlans.Repo.all(Oban.Job)
    assert id == meal.id

    DinnerPlans.Repo.query!("UPDATE meals SET nutrition_estimated_at = now()")
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}")
    assert has_element?(view, "#meal-nutrition-failed")

    DinnerPlans.Repo.query!(
      "UPDATE meals SET kcal = 612, protein_g = 35, carbs_g = 60, fat_g = 22, fiber_g = 9"
    )

    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}")
    assert has_element?(view, "#meal-kcal", "≈ 612")
    refute has_element?(view, "#meal-nutrition-pending")
    assert has_element?(view, "#meal-nutrition dd", "35 g")
    assert has_element?(view, "#meal-nutrition", "Per serving · serves 4")
    assert has_element?(view, "#meal-nutrition", "Estimated by Claude")

    # Nothing to estimate from, nothing to show.
    takeaway = Kitchen.create_meal!(%{title: "Takeaway"}, scope: account)
    {:ok, view, _html} = live(conn, ~p"/meals/#{takeaway}")
    refute has_element?(view, "#meal-nutrition")
  end

  test "leaves a meal someone else deletes", %{account: account, conn: conn} do
    meal = Kitchen.create_meal!(%{title: "Soup"}, scope: account)
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}")
    Kitchen.destroy_meal!(meal, scope: account)
    assert_redirect(view, ~p"/meals")
  end

  test "searches meals and pages through them", %{account: account, conn: conn} do
    for n <- 1..25,
        do:
          Kitchen.create_meal!(%{title: "Stew #{String.pad_leading("#{n}", 2, "0")}"},
            scope: account
          )

    {:ok, view, _html} = live(conn, ~p"/meals")
    assert has_element?(view, "#meal-pages", "Page 1 of 2")
    assert has_element?(view, "#meals li", "No ingredients")

    view |> element("#meal-pages a[aria-label='Next page']") |> render_click()
    assert_patch(view, ~p"/meals?page=2")
    assert has_element?(view, "#meals", "Stew 25")
    refute has_element?(view, "#meals", "Stew 01")

    view |> form("#meal-search", q: "gochu") |> render_change()
    assert_patch(view, ~p"/meals?q=gochu")
    assert has_element?(view, "#meals", "Old")
    refute has_element?(view, "#meals", "No ingredients")
    refute has_element?(view, "#meals", "Stew")
    refute has_element?(view, "#meal-pages")

    view |> form("#meal-search", q: "", sort: "ingredient_count") |> render_change()
    assert_patch(view, ~p"/meals?sort=ingredient_count")
    assert has_element?(view, "#meal-pages", "Page 1 of 2")

    # By Claude's estimates, which show on the rows; meals without one go last.
    DinnerPlans.Repo.query!("UPDATE meals SET kcal = 900, protein_g = 10 WHERE title = 'Stew 02'")
    DinnerPlans.Repo.query!("UPDATE meals SET kcal = 400, protein_g = 45 WHERE title = 'Stew 03'")

    view |> form("#meal-search", q: "", sort: "kcal") |> render_change()
    assert view |> element("#meals") |> render() =~ ~r/Stew 03.*≈ 400 kcal.*Stew 02.*≈ 900 kcal/s

    view |> form("#meal-search", q: "", sort: "protein_g") |> render_change()
    assert_patch(view, ~p"/meals?sort=protein_g")
    assert view |> element("#meals") |> render() =~ ~r/Stew 03.*≈ 45 g.*Stew 02/s

    # Reversing keeps meals without an estimate last.
    view |> element("#meal-order", "Most") |> render_click()
    assert_patch(view, ~p"/meals?order=asc&sort=protein_g")
    assert has_element?(view, "#meal-order", "Least")
    assert view |> element("#meals") |> render() =~ ~r/Stew 02.*Stew 03.*Stew 01/s

    # 30 g in 300 kcal beats 45 g in 900.
    DinnerPlans.Repo.query!("UPDATE meals SET kcal = 300, protein_g = 30 WHERE title = 'Stew 04'")
    DinnerPlans.Repo.query!("UPDATE meals SET kcal = 900, protein_g = 45 WHERE title = 'Stew 03'")
    view |> form("#meal-search", q: "", sort: "protein_per_100_kcal") |> render_change()

    assert view |> element("#meals") |> render() =~
             ~r/Stew 04.*≈ 10.0 g\/100 kcal.*Stew 03.*≈ 5.0 g.*Stew 02.*≈ 1.1 g/s

    # When a meal was last cooked shows only when sorting by it.
    [stew] = Kitchen.search_meals!("Stew 05", scope: account)

    Kitchen.plan_day!(Date.add(DinnerPlansWeb.CoreComponents.today(), -1), stew.id,
      scope: account
    )

    view |> form("#meal-search", q: "Stew 0", sort: "times_cooked") |> render_change()
    refute has_element?(view, "#meals", "Yesterday")

    assert view |> element("#meals") |> render() =~
             ~r/Stew 05.*Cooked once.*Stew 01.*Never cooked/s

    view |> form("#meal-search", q: "Stew 0", sort: "last_cooked_on") |> render_change()
    assert view |> element("#meals") |> render() =~ ~r/Stew 01.*Never cooked.*Stew 05.*Yesterday/s
  end

  defp claude_answer(text) do
    %{
      "stop_reason" => "end_turn",
      "content" => [
        %{"type" => "thinking", "thinking" => ""},
        %{"type" => "text", "text" => text}
      ]
    }
  end
end
