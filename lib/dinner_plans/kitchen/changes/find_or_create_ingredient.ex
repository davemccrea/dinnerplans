defmodule DinnerPlans.Kitchen.Changes.FindOrCreateIngredient do
  @moduledoc """
  Points the row at the ingredient named by `ingredient_name`, creating a custom one if
  none matches. A heading row has no name and no ingredient.
  """
  use Ash.Resource.Change

  @impl true
  def change(changeset, _opts, context) do
    name = Ash.Changeset.get_argument(changeset, :ingredient_name)

    cond do
      name not in [nil, ""] ->
        # In a before_action so validating a form never creates ingredients.
        Ash.Changeset.before_action(changeset, fn changeset ->
          ingredient =
            DinnerPlans.Kitchen.ingredient_named!(
              name,
              Ash.Context.to_opts(context, tenant: changeset.tenant)
            )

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
