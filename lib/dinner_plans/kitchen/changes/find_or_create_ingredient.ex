defmodule DinnerPlans.Kitchen.Changes.FindOrCreateIngredient do
  @moduledoc "Points the row at the ingredient named by `ingredient_name`, creating a custom one if none matches."
  use Ash.Resource.Change

  alias DinnerPlans.Kitchen

  @impl true
  def change(changeset, _opts, _context) do
    # In a before_action so validating a form never creates ingredients.
    Ash.Changeset.before_action(changeset, fn changeset ->
      name = Ash.Changeset.get_argument(changeset, :ingredient_name)
      opts = [tenant: changeset.tenant]

      ingredient =
        Kitchen.find_ingredient_by_name!(name, opts) ||
          Kitchen.create_custom_ingredient!(name, opts)

      Ash.Changeset.force_change_attribute(changeset, :ingredient_id, ingredient.id)
    end)
  end
end
