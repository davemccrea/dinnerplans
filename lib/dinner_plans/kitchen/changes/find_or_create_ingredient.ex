defmodule DinnerPlans.Kitchen.Changes.FindOrCreateIngredient do
  @moduledoc """
  Points the row at the ingredient named by `ingredient_name`, creating a custom one if
  none matches. A heading row has no name and no ingredient.
  """
  use Ash.Resource.Change

  alias DinnerPlans.Kitchen

  @impl true
  def change(changeset, _opts, _context) do
    name = Ash.Changeset.get_argument(changeset, :ingredient_name)

    cond do
      name not in [nil, ""] ->
        # In a before_action so validating a form never creates ingredients.
        Ash.Changeset.before_action(changeset, fn changeset ->
          opts = [tenant: changeset.tenant]

          ingredient =
            Kitchen.find_ingredient_by_name!(name, opts) ||
              Kitchen.create_custom_ingredient!(name, opts)

          changeset
          |> Ash.Changeset.force_change_attribute(:ingredient_id, ingredient.id)
          |> Ash.Changeset.force_change_attribute(:heading, nil)
        end)

      Ash.Changeset.get_attribute(changeset, :heading) ->
        Ash.Changeset.force_change_attribute(changeset, :ingredient_id, nil)

      true ->
        Ash.Changeset.add_error(changeset,
          field: :heading,
          message: "a heading can't be blank"
        )
    end
  end
end
