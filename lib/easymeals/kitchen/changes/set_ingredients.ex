defmodule Easymeals.Kitchen.Changes.SetIngredients do
  @moduledoc """
  Replaces a meal's ingredient rows from `[%{"name" => _, "amount" => _}]`. Each name
  becomes the catalog item with that en-GB name, or a custom ingredient.
  """
  use Ash.Resource.Change

  require Ash.Query
  alias Easymeals.Kitchen.{Ingredient, MealIngredient}

  @impl true
  def change(changeset, _opts, _context) do
    rows =
      changeset
      |> Ash.Changeset.get_argument(:ingredients)
      |> Enum.map(&%{name: String.trim(&1["name"] || ""), amount: blank_to_nil(&1["amount"])})
      |> Enum.reject(&(&1.name == ""))

    Ash.Changeset.after_action(changeset, fn _changeset, meal ->
      MealIngredient
      |> Ash.Query.filter(meal_id == ^meal.id)
      |> Ash.bulk_destroy!(:destroy, %{})

      rows
      |> Enum.with_index()
      |> Enum.map(fn {row, position} ->
        %{
          meal_id: meal.id,
          ingredient_id: find_or_create(row.name).id,
          amount: row.amount,
          position: position
        }
      end)
      |> Ash.bulk_create!(MealIngredient, :create, return_errors?: true)

      {:ok, meal}
    end)
  end

  defp find_or_create(name) do
    lower = String.downcase(name)

    Ingredient
    |> Ash.Query.filter(
      fragment("lower(?->>'en-GB')", names) == ^lower or
        fragment("lower(?)", custom_name) == ^lower
    )
    |> Ash.Query.limit(1)
    |> Ash.read_one!()
    |> case do
      nil -> Ash.create!(Ingredient, %{custom_name: name}, action: :create_custom)
      ingredient -> ingredient
    end
  end

  defp blank_to_nil(value) do
    case String.trim(value || "") do
      "" -> nil
      value -> value
    end
  end
end
