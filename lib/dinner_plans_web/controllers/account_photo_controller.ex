defmodule DinnerPlansWeb.AccountPhotoController do
  use DinnerPlansWeb, :controller

  alias DinnerPlans.Accounts

  # The URL carries the photo's hash (`<.avatar>`), so a new photo gets a new URL
  # and the browser (and the installed app) can keep this one for good.
  def show(conn, %{"id" => id}) do
    case Ecto.UUID.cast(id) do
      {:ok, id} ->
        send_photo(conn, Accounts.get_account_photo!(id, conn.assigns.current_scope.household_id))

      :error ->
        send_resp(conn, 404, "")
    end
  end

  defp send_photo(conn, %{photo: photo}) when is_binary(photo) do
    conn
    # Bring! serves JPEGs; browsers go by the image's own bytes either way.
    |> put_resp_content_type("image/jpeg", nil)
    |> put_resp_header("cache-control", "private, max-age=31536000, immutable")
    |> send_resp(200, photo)
  end

  defp send_photo(conn, _), do: send_resp(conn, 404, "")
end
