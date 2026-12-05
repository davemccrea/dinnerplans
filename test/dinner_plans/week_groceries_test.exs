defmodule DinnerPlans.WeekGroceriesTest do
  use DinnerPlans.DataCase, async: false

  alias DinnerPlans.BringStub
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.ShoppingList

  @monday ~D[2026-11-30]

  setup do
    account = account_fixture()
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])
    :ok = Kitchen.sync_bring(scope: account)

    soup =
      Kitchen.create_meal!(
        %{
          title: "Soup",
          meal_ingredients: [
            %{ingredient_name: "Onions", details: "1"},
            %{ingredient_name: "Gochujang"}
          ]
        },
        scope: account
      )

    Kitchen.plan_day!(@monday, soup.id, scope: account)
    Kitchen.mark_leave_off!("Gochujang", scope: account)
    %{account: account, soup: soup}
  end

  defp items(account) do
    groups = Kitchen.shopping_list!(@monday, %{}, scope: account)
    {groups, Map.new(for(g <- groups, i <- g.items, do: {i.ingredient.name, i}))}
  end

  test "a send puts out ticked items; after it, unchanged ones are sent and changed ones not",
       %{account: account, soup: soup} do
    {groups, %{"Onions" => onions, "Gochujang" => gochujang}} = items(account)
    assert %{changed?: true, sent?: false} = onions
    # Left off: unticked unless ticked.
    refute ShoppingList.ticked?(gochujang, [])
    assert ShoppingList.ticked?(gochujang, [gochujang.ingredient.id])
    assert ShoppingList.to_send(groups, []) == 1

    assert :ok = Kitchen.send_to_bring(@monday, %{}, scope: account)
    assert_received {:bring_saved, "lidl", %{"changes" => [%{"itemId" => "Zwiebeln"}]}}

    {groups, %{"Onions" => onions, "Gochujang" => gochujang}} = items(account)
    assert %{changed?: false, sent?: true} = onions
    # Left out of the send: still new, so it can go later.
    assert %{changed?: true, sent?: false} = gochujang
    assert ShoppingList.to_send(groups, []) == 0

    Kitchen.update_meal!(
      soup,
      %{
        meal_ingredients: [
          %{ingredient_name: "Onions", details: "2"},
          %{ingredient_name: "Gochujang"}
        ]
      },
      scope: account
    )

    {_groups, %{"Onions" => onions}} = items(account)
    assert %{changed?: true, sent?: false} = onions

    assert :ok =
             Kitchen.send_to_bring(@monday, %{toggled: [gochujang.ingredient.id]}, scope: account)

    assert_received {:bring_saved, "lidl", %{"changes" => changes}}
    assert length(changes) == 2
  end
end
