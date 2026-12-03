defmodule Easymeals.Bring.Client do
  @moduledoc """
  Talks to Bring!'s unofficial API, as used by its apps and the open-source
  `bring-api` libraries. Credentials come from `BRING_EMAIL` and `BRING_PASSWORD`.
  """

  @api "https://api.getbring.com/rest"
  @web "https://web.getbring.com"
  # The public key the Bring! web app sends; not a secret.
  @api_key "cof4Nc6D8saplXjE3h3HXqHH8m7VU2i1Gs0g85Sp"

  @doc "Every list on the account, as `%{uuid: _, name: _}`."
  def lists do
    with {:ok, session} <- login(),
         {:ok, body} <- get(session, "/bringusers/#{session.uuid}/lists") do
      {:ok, Enum.map(body["lists"], &%{uuid: &1["listUuid"], name: &1["name"]})}
    end
  end

  @doc "The item catalog for a locale, as `[%{key: german_key, name: localised_name}]`."
  def catalog(locale) do
    case Req.get(req(), url: "#{@web}/locale/catalog.#{locale}.json") do
      {:ok, %{status: 200, body: %{"catalog" => %{"sections" => sections}}}} ->
        {:ok,
         for(
           section <- sections,
           item <- section["items"],
           do: %{key: item["itemId"], name: item["name"]}
         )}

      other ->
        error(other)
    end
  end

  @doc "The keys or custom names of the items still to buy on a list."
  def list_items(list_uuid) do
    with {:ok, session} <- login(),
         {:ok, body} <- get(session, "/v2/bringlists/#{list_uuid}") do
      {:ok, Enum.map(body["items"]["purchase"], & &1["itemId"])}
    end
  end

  @doc """
  Puts items on a list. Each item is `%{name: key_or_custom_name, specification: amount}`.
  An item already on the list gets the new specification rather than a duplicate.
  """
  def save_items(list_uuid, items) do
    with {:ok, session} <- login() do
      changes =
        Enum.map(items, fn item ->
          %{itemId: item.name, spec: item.specification || "", uuid: "", operation: "TO_PURCHASE"}
        end)

      case Req.put(req(session),
             url: "#{@api}/v2/bringlists/#{list_uuid}/items",
             json: %{changes: changes, sender: ""}
           ) do
        {:ok, %{status: status}} when status in 200..299 -> :ok
        other -> error(other)
      end
    end
  end

  defp login do
    with {:ok, email} <- env("BRING_EMAIL"),
         {:ok, password} <- env("BRING_PASSWORD") do
      case Req.post(req(),
             url: "#{@api}/v2/bringauth",
             form: [email: email, password: password]
           ) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, %{uuid: body["uuid"], token: body["access_token"]}}

        other ->
          error(other)
      end
    end
  end

  defp get(session, path) do
    case Req.get(req(session), url: @api <> path) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      other -> error(other)
    end
  end

  defp req(session \\ nil) do
    auth =
      if session,
        do: [authorization: "Bearer #{session.token}", "x-bring-user-uuid": session.uuid],
        else: []

    Req.new(
      [
        headers:
          [
            "x-bring-api-key": @api_key,
            "x-bring-client": "webApp",
            "x-bring-country": "GB"
          ] ++ auth,
        retry: false
      ] ++ Application.get_env(:easymeals, :bring_req_options, [])
    )
  end

  defp env(name) do
    case System.get_env(name) do
      value when value in [nil, ""] -> {:error, "#{name} is not set"}
      value -> {:ok, value}
    end
  end

  defp error({:ok, %{status: status}}), do: {:error, "Bring! answered #{status}"}
  defp error({:error, exception}), do: {:error, Exception.message(exception)}
end
