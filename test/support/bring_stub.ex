defmodule DinnerPlans.BringStub do
  @moduledoc "Stands in for Bring!'s API in tests. Records saved items to the test process."
  import Plug.Conn

  @doc """
  `listed` maps a list's uuid to the item ids already on it. A catalog item's
  `name` is English; its `sv` name, if any, is Swedish. `language` is the
  account's language in Bring!.

  `lists` may instead map a Bring! user uuid to that user's lists. Signing in
  as partner@example.com is user-2; any other email is user-1.
  """
  def stub(
        lists,
        catalog \\ [%{key: "Zwiebeln", name: "Onions", sv: "Lök"}],
        listed \\ %{},
        language \\ "en"
      ) do
    test = self()

    Req.Test.stub(DinnerPlans.Bring.Client, fn conn ->
      case {conn.method, conn.request_path} do
        {"POST", "/rest/v2/bringauth"} ->
          {:ok, body, conn} = read_body(conn)

          if URI.decode_query(body)["password"] == "secret" do
            email = URI.decode_query(body)["email"]

            Req.Test.json(conn, %{
              "uuid" => if(email == "partner@example.com", do: "user-2", else: "user-1"),
              "email" => email,
              "access_token" => "token",
              "refresh_token" => "refresh"
            })
          else
            send_resp(conn, 401, "")
          end

        {"POST", "/rest/v2/bringauth/token"} ->
          {:ok, body, conn} = read_body(conn)

          if URI.decode_query(body)["refresh_token"] == "refresh",
            do: Req.Test.json(conn, %{"access_token" => "token"}),
            else: send_resp(conn, 400, "")

        # user-1 has a name and photo in Bring!; user-2 has neither.
        {"GET", "/rest/v2/bringusers/" <> uuid} ->
          Req.Test.json(conn, %{
            "userLocale" => %{"language" => language, "country" => "SE"},
            "name" => if(uuid == "user-1", do: "Sam", else: ""),
            "photoPath" => if(uuid == "user-1", do: "bring/user/portrait/photo-1", else: ""),
            "publicUserUuid" => "public-#{uuid}"
          })

        {"GET", "/rest/bringusers/" <> user_lists} ->
          user = String.trim_trailing(user_lists, "/lists")
          users_lists = if is_map(lists), do: Map.fetch!(lists, user), else: lists

          Req.Test.json(conn, %{
            "lists" => Enum.map(users_lists, &%{"listUuid" => &1.uuid, "name" => &1.name})
          })

        {"GET", "/locale/catalog.en-GB.json"} ->
          items = Enum.map(catalog, &%{"itemId" => &1.key, "name" => &1.name})
          Req.Test.json(conn, %{"catalog" => %{"sections" => [%{"items" => items}]}})

        {"GET", "/locale/catalog.sv-SE.json"} ->
          items = Enum.map(catalog, &%{"itemId" => &1.key, "name" => &1[:sv] || &1.name})
          Req.Test.json(conn, %{"catalog" => %{"sections" => [%{"items" => items}]}})

        {"GET", "/rest/v2/bringlists/" <> uuid} ->
          items = Enum.map(Map.get(listed, uuid, []), &%{"itemId" => &1, "specification" => ""})

          # Like Bring!, leave out "purchase" when nothing is left to buy.
          purchase = if items == [], do: %{}, else: %{"purchase" => items}
          Req.Test.json(conn, %{"uuid" => uuid, "items" => Map.put(purchase, "recently", [])})

        {"PUT", "/rest/v2/bringlists/" <> rest} ->
          {:ok, body, conn} = read_body(conn)
          send(test, {:bring_saved, String.trim_trailing(rest, "/items"), JSON.decode!(body)})
          send_resp(conn, 204, "")
      end
    end)
  end
end
