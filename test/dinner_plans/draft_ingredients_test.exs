defmodule DinnerPlans.DraftIngredientsTest do
  use DinnerPlans.DataCase, async: true

  alias DinnerPlans.ClaudeStub
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.Ingredient

  setup do
    account = account_fixture()

    Ash.create!(
      Ingredient,
      %{
        key: "Ingwer",
        names: %{"en-GB" => "Ginger", "sv-SE" => "Ingefära"},
        section_key: "Zutaten & Gewürze",
        section_names: %{"en-GB" => "Ingredients & Spices"},
        section_position: 4
      },
      action: :import_catalog_item,
      tenant: account.household_id
    )

    %{account: account}
  end

  test "a pasted list falls back to plain rows, spoons dropped, when Claude fails", %{
    account: account
  } do
    ClaudeStub.stub(529)

    assert Kitchen.tidy_ingredients!("- 2 ingefära\n\n1 tbsp sumac", scope: account) == [
             %{details: "2", ingredient_name: "Ginger"},
             %{details: nil, ingredient_name: "sumac"}
           ]
  end

  test "Claude's look goes on a new name's custom ingredient; known names keep theirs", %{
    account: account
  } do
    Kitchen.mark_leave_off!("Sugar", scope: account)

    ClaudeStub.stub([
      %{details: "2", name: "ingefära", category: "", icon: ""},
      %{details: "", name: "Galangal", category: "Ingredients & Spices", icon: "ginger"},
      %{details: "", name: "Sumac", category: "Exotic", icon: "Sumac"}
    ])

    assert [
             %{ingredient_name: "Ginger", details: "2"},
             %{ingredient_name: "Galangal"},
             %{ingredient_name: "Sumac"}
           ] = Kitchen.suggest_ingredients!("Curry", scope: account)

    assert_received {:claude, %{"messages" => [%{"content" => content}], "system" => system}}
    assert content =~ "dinner: Curry"
    assert system =~ ~r/Left off.*\n\s*Sugar/

    galangal = Kitchen.find_ingredient_by_name!("Galangal", scope: account)
    assert {galangal.icon_key, galangal.section_key} == {"Ingwer", "Zutaten & Gewürze"}
    # Made up: not Bring!'s, so nothing is saved.
    refute Kitchen.find_ingredient_by_name!("Sumac", scope: account)
  end

  test "suggesting fails when Claude does", %{account: account} do
    ClaudeStub.stub(529)
    assert {:error, _} = Kitchen.suggest_ingredients("Curry", scope: account)
  end
end
