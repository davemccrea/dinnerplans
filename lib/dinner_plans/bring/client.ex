defmodule DinnerPlans.Bring.Client do
  @moduledoc """
  Talks to Bring!'s unofficial API, as used by its apps and the open-source
  `bring-api` libraries. Calls on an account take a session from `refresh/2`
  (see `DinnerPlans.Accounts.bring_session/1`).
  """

  @api "https://api.getbring.com/rest"
  @web "https://web.getbring.com"
  # The public key the Bring! web app sends; not a secret.
  @api_key "cof4Nc6D8saplXjE3h3HXqHH8m7VU2i1Gs0g85Sp"

  @doc """
  Checks an email and password with Bring!: `{:ok, %{bring_uuid: _, email: _, refresh_token: _, token: _}}`,
  `{:error, :rejected}` for wrong credentials, or `{:error, reason}`.
  """
  def sign_in(email, password) do
    case Req.post(req(), url: "#{@api}/v2/bringauth", form: [email: email, password: password]) do
      {:ok, %{status: 200, body: body}} ->
        {:ok,
         %{
           bring_uuid: body["uuid"],
           email: body["email"],
           refresh_token: body["refresh_token"],
           token: body["access_token"]
         }}

      # Bring! answers 400 or 401 to wrong credentials.
      {:ok, %{status: status}} when status in [400, 401] ->
        {:error, :rejected}

      other ->
        error(other)
    end
  end

  @doc "A session from a refresh token, or `{:error, :rejected}` once Bring! stops accepting it."
  def refresh(bring_uuid, refresh_token) do
    case Req.post(req(),
           url: "#{@api}/v2/bringauth/token",
           form: [grant_type: "refresh_token", refresh_token: refresh_token]
         ) do
      {:ok, %{status: 200, body: body}} -> {:ok, %{uuid: bring_uuid, token: body["access_token"]}}
      {:ok, %{status: status}} when status in [400, 401] -> {:error, :rejected}
      other -> error(other)
    end
  end

  @doc """
  The account's profile in Bring!: `{:ok, %{locale: _, name: _, photo: _}}`.
  The locale is one the app offers, sv-SE for Swedish, else en-GB. The photo is
  the image's bytes, and nil without a photo.
  """
  def profile(session) do
    with {:ok, body} <- get(session, "/v2/bringusers/#{session.uuid}"),
         {:ok, photo} <- photo(blank_to_nil(body["photoPath"]) && body["publicUserUuid"]) do
      {:ok,
       %{
         locale: if(body["userLocale"]["language"] == "sv", do: "sv-SE", else: "en-GB"),
         name: blank_to_nil(body["name"]),
         photo: photo
       }}
    end
  end

  # Profile pictures are public: no session needed.
  defp photo(nil), do: {:ok, nil}

  defp photo(public_uuid) do
    case Req.get(req(),
           url: "#{@api}/v2/bringusers/profilepictures/#{public_uuid}",
           decode_body: false
         ) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      other -> error(other)
    end
  end

  defp blank_to_nil(value) when value in [nil, ""], do: nil
  defp blank_to_nil(value), do: value

  @doc "Every list on the account, as `%{uuid: _, name: _}`."
  def lists(session) do
    with {:ok, body} <- get(session, "/bringusers/#{session.uuid}/lists") do
      {:ok, Enum.map(body["lists"], &%{uuid: &1["listUuid"], name: &1["name"]})}
    end
  end

  @doc """
  The item catalog for a locale, as `[%{key: german_key, name: localised_name, section: _,
  section_key: german_section_id, section_position: _}]`; sections come in Bring!'s order, from 0.
  """
  def catalog(locale) do
    case Req.get(req(), url: "#{@web}/locale/catalog.#{locale}.json") do
      {:ok, %{status: 200, body: %{"catalog" => %{"sections" => sections}}}} ->
        {:ok,
         for(
           {section, position} <- Enum.with_index(sections),
           item <- section["items"],
           do: %{
             key: item["itemId"],
             name: item["name"],
             section: section["name"],
             section_key: section["sectionId"],
             section_position: position
           }
         )}

      other ->
        error(other)
    end
  end

  @doc "The keys or custom names of the items still to buy on a list."
  def list_items(session, list_uuid) do
    with {:ok, body} <- get(session, "/v2/bringlists/#{list_uuid}") do
      # Bring! leaves out "purchase" when nothing is left to buy.
      {:ok, Enum.map(body["items"]["purchase"] || [], & &1["itemId"])}
    end
  end

  @doc """
  Puts items on a list. Each item is `%{name: key_or_custom_name, specification: details}`.
  An item already on the list gets the new specification rather than a duplicate.
  """
  def save_items(session, list_uuid, items) do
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

  @doc """
  Gives a custom item on a list the icon of the catalog item `icon_key` and the section
  `section_key` (Bring!'s German section id); nil leaves Bring!'s default. Bring! keeps
  one such record per list and item, and saving again replaces it.
  """
  def save_item_details(session, list_uuid, name, icon_key, section_key) do
    case Req.post(req(session),
           url: "#{@api}/v2/bringlistitemdetails",
           # Only multipart: Bring! refuses a urlencoded body here.
           form_multipart: [
             listUuid: list_uuid,
             itemId: name,
             userIconItemId: icon_key || "",
             userSectionId: section_key || "",
             assignedTo: ""
           ]
         ) do
      {:ok, %{status: status}} when status in 200..299 -> :ok
      other -> error(other)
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
      ] ++ Application.get_env(:dinner_plans, :bring_req_options, [])
    )
  end

  defp error({:ok, %{status: status}}), do: {:error, "Bring! answered #{status}"}
  defp error({:error, exception}), do: {:error, Exception.message(exception)}
end
