defmodule DinnerPlans.BringStub do
  @moduledoc "Stands in for Bring!'s API in tests. Records saved items to the test process."
  import Plug.Conn

  @doc """
  `listed` maps a list's uuid to the item ids already on it. A catalog item's
  `name` is English; its `sv` name, if any, is Swedish. Its `section` (and `sv_section`)
  default to Fruits & Vegetables; neighbouring items with one section share it. `language` is the
  account's language in Bring!.

  A list with `fail: true` answers 500 to reading or saving its items.

  `lists` may instead map a Bring! user uuid to that user's lists. Signing in
  as partner@example.com is user-2; any other email is user-1.
  """
  def stub(
        lists,
        catalog \\ [%{key: "Zwiebeln", name: "Onions", sv: "Lök"}],
        listed \\ %{},
        language \\ "en"
      ) do
    s = %{test: self(), lists: lists, catalog: catalog, listed: listed, language: language}
    Req.Test.stub(DinnerPlans.Bring.Client, &route(&1.method, &1.request_path, &1, s))
  end

  defp route("POST", "/rest/v2/bringauth", conn, _s) do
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
  end

  defp route("POST", "/rest/v2/bringauth/token", conn, _s) do
    {:ok, body, conn} = read_body(conn)

    if URI.decode_query(body)["refresh_token"] == "refresh",
      do: Req.Test.json(conn, %{"access_token" => "token"}),
      else: send_resp(conn, 400, "")
  end

  defp route("GET", "/rest/v2/bringusers/profilepictures/public-user-1", conn, _s) do
    send_resp(conn, 200, "photo-1-bytes")
  end

  # user-1 has a name and photo in Bring!; user-2 has neither.
  defp route("GET", "/rest/v2/bringusers/" <> uuid, conn, s) do
    Req.Test.json(conn, %{
      "userLocale" => %{"language" => s.language, "country" => "SE"},
      "name" => if(uuid == "user-1", do: "Sam", else: ""),
      "photoPath" => if(uuid == "user-1", do: "bring/user/portrait/photo-1", else: ""),
      "publicUserUuid" => "public-#{uuid}"
    })
  end

  defp route("GET", "/rest/bringusers/" <> user_lists, conn, s) do
    user = String.trim_trailing(user_lists, "/lists")
    users_lists = if is_map(s.lists), do: Map.fetch!(s.lists, user), else: s.lists

    Req.Test.json(conn, %{
      "lists" => Enum.map(users_lists, &%{"listUuid" => &1.uuid, "name" => &1.name})
    })
  end

  defp route("GET", "/locale/catalog.en-GB.json", conn, s) do
    Req.Test.json(conn, catalog(s.catalog, & &1.name, &(&1[:section] || "Fruits & Vegetables")))
  end

  defp route("GET", "/locale/catalog.sv-SE.json", conn, s) do
    Req.Test.json(
      conn,
      catalog(s.catalog, &(&1[:sv] || &1.name), &(&1[:sv_section] || "Frukt & grönt"))
    )
  end

  defp route("POST", "/rest/v2/bringlistitemdetails", conn, s) do
    conn = Plug.Parsers.call(conn, Plug.Parsers.init(parsers: [:multipart]))
    send(s.test, {:bring_details, conn.body_params})
    send_resp(conn, 200, "{}")
  end

  defp route(method, "/rest/v2/bringlists/" <> rest, conn, s)
       when method in ["GET", "PUT"] do
    uuid = String.trim_trailing(rest, "/items")

    if uuid in failing(s.lists),
      do: send_resp(conn, 500, ""),
      else: list_route(method, uuid, conn, s)
  end

  # Neighbouring items with the same (English) section share it, in the catalog's order: like
  # Bring!, every language has the same sections in the same order.
  defp catalog(items, name, section) do
    sections =
      items
      |> Enum.chunk_by(& &1[:section])
      |> Enum.map(fn [first | _] = chunk ->
        %{
          "sectionId" => first[:section] || "Fruits & Vegetables",
          "name" => section.(first),
          "items" => Enum.map(chunk, &%{"itemId" => &1.key, "name" => name.(&1)})
        }
      end)

    %{"catalog" => %{"sections" => sections}}
  end

  defp failing(lists) when is_map(lists), do: lists |> Map.values() |> Enum.concat() |> failing()
  defp failing(lists), do: for(%{fail: true, uuid: uuid} <- lists, do: uuid)

  defp list_route("GET", uuid, conn, s) do
    items = Enum.map(Map.get(s.listed, uuid, []), &%{"itemId" => &1, "specification" => ""})

    # Like Bring!, leave out "purchase" when nothing is left to buy.
    purchase = if items == [], do: %{}, else: %{"purchase" => items}
    Req.Test.json(conn, %{"uuid" => uuid, "items" => Map.put(purchase, "recently", [])})
  end

  defp list_route("PUT", uuid, conn, s) do
    {:ok, body, conn} = read_body(conn)
    send(s.test, {:bring_saved, uuid, JSON.decode!(body)})
    send_resp(conn, 204, "")
  end
end
