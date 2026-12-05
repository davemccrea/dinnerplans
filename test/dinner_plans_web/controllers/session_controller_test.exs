defmodule DinnerPlansWeb.SessionControllerTest do
  use DinnerPlansWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias DinnerPlans.BringStub
  alias DinnerPlans.Kitchen

  setup do
    BringStub.stub([%{uuid: "lidl", name: "Lidl"}])
    :ok
  end

  defp sign_in_with(conn, email, password) do
    post(conn, ~p"/sign-in", %{"account" => %{"email" => email, "password" => password}})
  end

  test "pages need an account", %{conn: conn} do
    assert redirected_to(get(conn, ~p"/meals")) == ~p"/sign-in"
    assert redirected_to(get(conn, ~p"/files/#{Ecto.UUID.generate()}")) == ~p"/sign-in"
    assert html_response(get(conn, ~p"/sign-in"), 200) =~ "Bring! account"
  end

  test "an invited Bring! account signs in and gets its lists", %{conn: conn} do
    conn = sign_in_with(conn, " Family@Example.com ", "secret")
    assert redirected_to(conn) == ~p"/"
    # A persistent cookie, so a browser restart keeps the phone signed in.
    assert conn.resp_cookies["_dinner_plans_key"].max_age > 365 * 24 * 60 * 60

    account = DinnerPlans.Accounts.get_signed_in_account!(get_session(conn, :account_id))
    assert [%{uuid: "lidl"}] = Kitchen.list_bring_lists!(scope: account)
    assert {:ok, view, _html} = live(recycle(conn), ~p"/")

    # The Bring! profile photo shows top right, served from our copy and cached for good.
    assert %{name: "Sam", photo_hash: hash} = account
    src = "/accounts/#{account.id}/photo?v=#{hash}"
    assert has_element?(view, ~s(#header-avatar img[src="#{src}"]))

    photo = get(recycle(conn), src)
    assert response(photo, 200) == "photo-1-bytes"
    assert get_resp_header(photo, "cache-control") == ["private, max-age=31536000, immutable"]

    # Not to another household.
    other = account_fixture(%{bring_uuid: "user-9", email: "other@example.com"})
    assert response(get(sign_in(build_conn(), other), src), 404)
  end

  test "an account without a Bring! photo shows its initial", %{conn: conn} do
    conn = sign_in_with(conn, "partner@example.com", "secret")
    account = DinnerPlans.Accounts.get_signed_in_account!(get_session(conn, :account_id))
    assert %{name: nil, photo_hash: nil} = account

    {:ok, view, _html} = live(recycle(conn), ~p"/")
    refute has_element?(view, "#header-avatar img")
    assert has_element?(view, "#header-avatar", "P")
  end

  test "an invite link signs someone into the inviter's household, once", %{conn: conn} do
    mine = account_fixture()
    soup = Kitchen.create_meal!(%{title: "Soup"}, scope: mine)

    invite =
      DinnerPlans.Accounts.get_household!(mine.household_id) |> DinnerPlans.Accounts.new_invite!()

    assert html_response(get(conn, ~p"/join/#{invite.invite_token}"), 200) =~ "plan together"

    joined =
      post(conn, ~p"/sign-in", %{
        "account" => %{
          "email" => "partner@example.com",
          "password" => "secret",
          "invite" => invite.invite_token
        }
      })

    assert redirected_to(joined) == ~p"/"
    partner = DinnerPlans.Accounts.get_signed_in_account!(get_session(joined, :account_id))
    assert partner.household_id == mine.household_id
    assert partner.id != mine.id
    assert [%{id: id}] = Kitchen.list_meals!(scope: partner)
    assert id == soup.id

    used =
      post(build_conn(), ~p"/sign-in", %{
        "account" => %{
          "email" => "family@example.com",
          "password" => "secret",
          "invite" => invite.invite_token
        }
      })

    assert html_response(used, 200) =~ "used or replaced"
    assert DinnerPlans.Accounts.get_signed_in_account!(mine.id).household_id == mine.household_id
  end

  test "signing in again stays in the same household", %{conn: conn} do
    mine = account_fixture()
    conn = sign_in_with(conn, "family@example.com", "secret")
    assert get_session(conn, :account_id) == mine.id
    assert DinnerPlans.Accounts.get_signed_in_account!(mine.id).household_id == mine.household_id
  end

  test "a new account starts in its Bring! language, and a returning one keeps its choice", %{
    conn: conn
  } do
    BringStub.stub(
      [%{uuid: "lidl", name: "Lidl"}],
      [%{key: "Zwiebeln", name: "Onions"}],
      %{},
      "sv"
    )

    conn = sign_in_with(conn, "family@example.com", "secret")
    account = DinnerPlans.Accounts.get_signed_in_account!(get_session(conn, :account_id))
    assert account.locale == "sv-SE"
    assert html_response(get(recycle(conn), ~p"/settings"), 200) =~ "Inställningar"

    DinnerPlans.Accounts.set_account_locale!(account, "en-GB")
    sign_in_with(build_conn(), "family@example.com", "secret")
    assert DinnerPlans.Accounts.get_signed_in_account!(account.id).locale == "en-GB"
  end

  test "an email not on the allow-list is refused without asking Bring!", %{conn: conn} do
    Req.Test.stub(DinnerPlans.Bring.Client, fn _ -> raise "Bring! was asked" end)
    conn = sign_in_with(conn, "stranger@example.com", "secret")

    assert html_response(conn, 200) =~ "isn&#39;t invited"
    refute get_session(conn, :account_id)
  end

  test "a wrong password is refused", %{conn: conn} do
    conn = sign_in_with(conn, "family@example.com", "wrong")

    assert html_response(conn, 200) =~ "doesn&#39;t know that email and password"
    refute get_session(conn, :account_id)
  end

  test "each account sees only its own meals", %{conn: conn} do
    mine = account_fixture()
    theirs = account_fixture(%{bring_uuid: "user-2", email: "friend@example.com"})
    Kitchen.create_meal!(%{title: "My soup"}, scope: mine)
    their_pie = Kitchen.create_meal!(%{title: "Their pie"}, scope: theirs)

    {:ok, _view, html} = live(sign_in(conn, mine), ~p"/meals")
    assert html =~ "My soup"
    refute html =~ "Their pie"

    assert_raise Ash.Error.Invalid, fn -> live(sign_in(conn, mine), ~p"/meals/#{their_pie}") end
  end
end
