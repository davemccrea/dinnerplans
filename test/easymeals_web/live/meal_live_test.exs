defmodule EasymealsWeb.MealLiveTest do
  use EasymealsWeb.ConnCase

  import Phoenix.LiveViewTest
  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.Ingredient

  setup do
    Ash.create!(Ingredient, %{key: "Zwiebeln", names: %{"en-GB" => "Onions"}},
      action: :import_catalog_item
    )

    Kitchen.create_meal!(%{title: "Old", ingredients: [%{"name" => "Gochujang"}]})
    :ok
  end

  test "creates a meal with ingredients, a link and a file, then deletes it", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/meals/new")

    # Catalog and custom ingredients are suggested.
    assert has_element?(view, ~s(#ingredient-names option[value="Onions"]))
    assert has_element?(view, ~s(#ingredient-names option[value="Gochujang"]))

    # Typing in the empty last row adds another.
    view
    |> form("#meal-form",
      meal: %{
        title: "Soup",
        ingredients: %{"0" => %{name: "Onions", amount: "2"}},
        links: %{"0" => "https://www.bbc.co.uk/food/soup"}
      }
    )
    |> render_change()

    assert has_element?(view, "#ingredient-1-name")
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
          ingredients: %{"0" => %{name: "Onions", amount: "2"}},
          links: %{"0" => "https://www.bbc.co.uk/food/soup"}
        }
      )
      |> render_submit()
      |> follow_redirect(conn)

    assert has_element?(show, "#meal-ingredients", "Onions")
    assert has_element?(show, "#meal-links a[target=_blank]", "www.bbc.co.uk")
    assert has_element?(show, "#meal-files a[target=_blank]", "recipe.pdf")

    [file] = Ash.read!(Kitchen.MealFile)
    file_conn = get(conn, ~p"/files/#{file.id}")
    assert file_conn.resp_body == "%PDF-1.4 soup"
    assert get_resp_header(file_conn, "content-type") == ["application/pdf"]

    {:ok, _index, _html} =
      show |> element("#delete-meal") |> render_click() |> follow_redirect(conn, ~p"/meals")

    assert Ash.read!(Kitchen.MealFile) == []
  end

  test "editing keeps rows and shows a bad link's error", %{conn: conn} do
    [meal] = Kitchen.list_meals!()
    {:ok, view, _html} = live(conn, ~p"/meals/#{meal}/edit")

    assert has_element?(view, ~s(#ingredient-0-name[value="Gochujang"]))
    assert has_element?(view, "#ingredient-1-name")

    view
    |> form("#meal-form", meal: %{title: "Old", links: %{"0" => "javascript:alert(1)"}})
    |> render_submit()

    assert has_element?(view, "#meal-error")
  end
end
