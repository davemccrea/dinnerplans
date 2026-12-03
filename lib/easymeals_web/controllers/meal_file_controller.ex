defmodule EasymealsWeb.MealFileController do
  use EasymealsWeb, :controller

  alias Easymeals.Kitchen

  def show(conn, %{"id" => id}) do
    file = Kitchen.get_meal_file!(id)
    filename = String.replace(file.filename, ~r/[^\w.\- ]/u, "_")

    conn
    |> put_resp_content_type(file.content_type, nil)
    |> put_resp_header("content-disposition", ~s(inline; filename="#{filename}"))
    |> send_resp(200, file.data)
  end
end
