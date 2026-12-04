defmodule DinnerPlans.Kitchen.Changes.MakeRoom do
  @moduledoc """
  Clears what a planned day can't sit beside on its date: eating out takes the whole day,
  and a meal replaces eating out and the same meal planned already.
  """
  use Ash.Resource.Change

  require Ash.Query

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.before_action(changeset, fn changeset ->
      date = Ash.Changeset.get_attribute(changeset, :date)
      meal_id = Ash.Changeset.get_attribute(changeset, :meal_id)
      query = Ash.Query.filter(changeset.resource, date == ^date)

      query =
        if Ash.Changeset.get_attribute(changeset, :eating_out),
          do: query,
          else: Ash.Query.filter(query, eating_out or meal_id == ^meal_id)

      Ash.bulk_destroy!(query, :destroy, %{},
        tenant: changeset.tenant,
        strategy: [:atomic, :stream]
      )

      changeset
    end)
  end
end
