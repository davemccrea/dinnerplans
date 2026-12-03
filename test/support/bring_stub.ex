defmodule Easymeals.BringStub do
  @moduledoc "Stands in for Bring!'s API in tests. Records saved items to the test process."
  import Plug.Conn

  @doc "`listed` maps a list's uuid to the item ids already on it."
  def stub(lists, catalog \\ [%{key: "Zwiebeln", name: "Onions"}], listed \\ %{}) do
    test = self()

    Req.Test.stub(Easymeals.Bring.Client, fn conn ->
      case {conn.method, conn.request_path} do
        {"POST", "/rest/v2/bringauth"} ->
          Req.Test.json(conn, %{"uuid" => "user-1", "access_token" => "token"})

        {"GET", "/rest/bringusers/user-1/lists"} ->
          Req.Test.json(conn, %{
            "lists" => Enum.map(lists, &%{"listUuid" => &1.uuid, "name" => &1.name})
          })

        {"GET", "/locale/catalog.en-GB.json"} ->
          items = Enum.map(catalog, &%{"itemId" => &1.key, "name" => &1.name})
          Req.Test.json(conn, %{"catalog" => %{"sections" => [%{"items" => items}]}})

        {"GET", "/rest/v2/bringlists/" <> uuid} ->
          items = Enum.map(Map.get(listed, uuid, []), &%{"itemId" => &1, "specification" => ""})

          Req.Test.json(conn, %{
            "uuid" => uuid,
            "items" => %{"purchase" => items, "recently" => []}
          })

        {"PUT", "/rest/v2/bringlists/" <> rest} ->
          {:ok, body, conn} = read_body(conn)
          send(test, {:bring_saved, String.trim_trailing(rest, "/items"), JSON.decode!(body)})
          send_resp(conn, 204, "")
      end
    end)
  end
end
