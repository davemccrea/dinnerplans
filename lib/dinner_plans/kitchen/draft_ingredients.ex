defmodule DinnerPlans.Kitchen.DraftIngredients do
  @moduledoc """
  A meal's ingredient rows drafted from its title (Claude suggests them) or from a
  recipe's pasted list (Claude tidies it; the plain parser splits it line by line when
  Claude is off or fails). Names match the household's known ones in either language.
  Claude's look for a new name, its Bring! category and icon, is saved on a custom
  ingredient made for it, as choosing them by hand would; a look Claude made up is not.
  """
  use Ash.Resource.Actions.Implementation

  alias DinnerPlans.Claude
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.IngredientLine
  alias DinnerPlans.Kitchen.Vocabulary

  @impl true
  def run(input, _opts, context) do
    opts = Ash.Context.to_opts(context)
    vocabulary = Kitchen.ingredient_vocabulary!(opts)

    with {:ok, rows} <- draft(input.arguments, vocabulary, context) do
      for {_details, name, look} <- rows, do: save_look(vocabulary, name, look, opts)

      {:ok,
       for(
         {details, name, _look} <- rows,
         do: %{details: details, ingredient_name: Vocabulary.resolve(vocabulary, name) || name}
       )}
    end
  end

  defp draft(%{text: text}, vocabulary, context) when is_binary(text) do
    with true <- Claude.enabled?(),
         {known, leave_off, locale, bring} = prompt(vocabulary, context),
         {:ok, [_ | _] = rows} <- Claude.tidy_ingredients(text, known, leave_off, locale, bring) do
      {:ok, rows}
    else
      _off_or_failed ->
        {:ok, for({details, name} <- IngredientLine.parse_all(text), do: {details, name, %{}})}
    end
  end

  defp draft(%{title: title}, vocabulary, context) when is_binary(title) do
    if Claude.enabled?() do
      {known, leave_off, locale, bring} = prompt(vocabulary, context)
      servings = DinnerPlans.Accounts.get_household!(context.actor.household_id).servings
      Claude.suggest_ingredients(title, known, leave_off, locale, servings, bring)
    else
      {:error, "Claude is off"}
    end
  end

  defp prompt(vocabulary, context) do
    {Vocabulary.names(vocabulary), Vocabulary.leave_off_names(vocabulary), context.actor.locale,
     %{
       catalog: Enum.map(Vocabulary.catalog(vocabulary), & &1.name),
       categories: Enum.map(Vocabulary.sections(vocabulary), & &1.name)
     }}
  end

  # Names already known keep their look; only Bring!'s own categories and icons count.
  defp save_look(vocabulary, name, look, opts) do
    icon = look[:icon] && Vocabulary.catalog_key(vocabulary, look.icon)
    section = look[:category] && Vocabulary.section_key(vocabulary, look.category)

    if !Vocabulary.resolve(vocabulary, name) and (icon || section) do
      ingredient = Kitchen.ingredient_named!(name, opts)

      if ingredient.key == nil and !ingredient.icon_key and !ingredient.section_key,
        do: Kitchen.customize_ingredient!(ingredient, icon, section, opts)
    end
  end
end
