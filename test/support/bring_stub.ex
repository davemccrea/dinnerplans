defmodule Easymeals.BringStub do
  @moduledoc "Stands in for Bring!'s API in tests. Records saved items to the test process."
  import Plug.Conn

  def stub(lists, catalog \\ [%{key: "Zwiebeln", name: "Onions"}]) do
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

        {"PUT", "/rest/v2/bringlists/" <> rest} ->
          {:ok, body, conn} = read_body(conn)
          send(test, {:bring_saved, String.trim_trailing(rest, "/items"), JSON.decode!(body)})
          send_resp(conn, 204, "")
      end
    end)
  end
end
