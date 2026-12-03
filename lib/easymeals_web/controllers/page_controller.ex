defmodule EasymealsWeb.PageController do
  use EasymealsWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
