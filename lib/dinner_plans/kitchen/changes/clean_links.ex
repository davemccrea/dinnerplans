defmodule DinnerPlans.Kitchen.Changes.CleanLinks do
  @moduledoc "Drops blank links and refuses anything but http(s), since links become hrefs."
  use Ash.Resource.Change

  @impl true
  def change(changeset, _opts, _context) do
    links =
      (Ash.Changeset.get_attribute(changeset, :links) || [])
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    if Enum.all?(links, &(URI.parse(&1).scheme in ["http", "https"])) do
      Ash.Changeset.force_change_attribute(changeset, :links, links)
    else
      Ash.Changeset.add_error(changeset,
        field: :links,
        message: "Links must start with http:// or https://"
      )
    end
  end
end
