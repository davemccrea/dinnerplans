defmodule DinnerPlans.Kitchen.Vocabulary do
  @moduledoc """
  Every name the household's ingredients go by, for answering "which ingredient does
  this typed name mean?" without asking the database on each keystroke. A name matches
  in any language and any case. Build it with `DinnerPlans.Kitchen.ingredient_vocabulary!/1`.
  """

  # entries: `{shown name, lowercased names in every language, ingredient}`.
  defstruct entries: [], catalog: [], sections: []

  @doc "From ingredients with `:name` and `:section_name` loaded."
  def new(ingredients) do
    entries =
      for i <- ingredients,
          do: {i.name, Enum.uniq(Enum.map([i.name | Map.values(i.names)], &normalize/1)), i}

    %__MODULE__{
      entries: entries,
      catalog:
        for(
          {name, aliases, %{key: key}} when key != nil <- entries,
          do: %{key: key, name: name, aliases: aliases}
        ),
      sections: sections_of(ingredients)
    }
  end

  @doc "The shown name of the ingredient this typed name means, or nil for a new one."
  def resolve(vocabulary, typed), do: typed |> find(vocabulary) |> shown()

  @doc "Up to six shown names containing `typed` in any language, the ones starting with it first."
  def matches(%__MODULE__{entries: entries}, typed), do: matching(entries, typed)

  @doc """
  The closest shown name to a new one, likely a typo or duplicate. 0.9 flags
  "Cayene pepper" but not "Garlic powder" next to "Garlic".
  """
  def suggestion(%__MODULE__{entries: entries}, typed) do
    typed = normalize(typed)

    {score, name} =
      for(
        {name, aliases, _} <- entries,
        alias <- aliases,
        do: {String.jaro_distance(typed, alias), name}
      )
      |> Enum.max(fn -> {0, nil} end)

    # 1.0 is an exact match: an existing ingredient, nothing to suggest.
    if typed != "" and score >= 0.9 and score < 1.0, do: name
  end

  @doc "Whether the ingredient this name means is usually at home (leave off)."
  def leave_off?(vocabulary, typed), do: match?(%{leave_off: true}, ingredient(vocabulary, typed))

  @doc "Not a Bring! catalog item, saved or not: it won't change language or get Bring!'s icon."
  def custom?(%__MODULE__{catalog: catalog}, typed),
    do: not Enum.any?(catalog, &(normalize(typed) in &1.aliases))

  @doc "A custom ingredient's chosen look as `%{section_name: _}`, or nil if it has none."
  def look(vocabulary, typed) do
    case ingredient(vocabulary, typed) do
      %{key: nil, icon_key: icon, section_key: section} = i when icon != nil or section != nil ->
        %{section_name: i.section_name}

      _ ->
        nil
    end
  end

  @doc "Where the ingredient sorts in Bring!'s section order; nil for a custom or new one."
  def section_position(vocabulary, typed),
    do: vocabulary |> ingredient(typed) |> then(&(&1 && &1.section_position))

  @doc "Shown names of every ingredient."
  def names(%__MODULE__{entries: entries}), do: for({name, _, _} <- entries, do: name)

  @doc "Shown names of the ingredients usually at home."
  def leave_off_names(%__MODULE__{entries: entries}),
    do: for({name, _, %{leave_off: true}} <- entries, do: name)

  @doc "The catalog's sections, in Bring!'s order, as `%{key: _, name: _}`."
  def sections(%__MODULE__{sections: sections}), do: sections

  @doc "Every Bring! catalog item, as `%{key: _, name: _, aliases: _}`."
  def catalog(%__MODULE__{catalog: catalog}), do: catalog

  @doc "Catalog items whose name in any language contains the query, the ones starting with it first."
  def catalog_matches(%__MODULE__{catalog: catalog}, typed) do
    names = matching(Enum.map(catalog, &{&1.name, &1.aliases, nil}), typed)
    Enum.flat_map(names, fn name -> Enum.filter(catalog, &(&1.name == name)) end)
  end

  @doc "A catalog item's shown name by its key, or the key if there is none."
  def catalog_name(%__MODULE__{catalog: catalog}, key),
    do: Enum.find_value(catalog, key, &(&1.key == key && &1.name))

  @doc "The key of the catalog item named so in any language, or nil."
  def catalog_key(%__MODULE__{catalog: catalog}, name),
    do: Enum.find_value(catalog, &(normalize(name) in &1.aliases && &1.key))

  @doc "The key of the section with this shown name, or nil."
  def section_key(%__MODULE__{sections: sections}, name),
    do: Enum.find_value(sections, &(&1.name == name && &1.key))

  defp ingredient(vocabulary, typed) do
    case find(typed, vocabulary) do
      {_, _, ingredient} -> ingredient
      nil -> nil
    end
  end

  # The actor's language wins a tie: one word can name different items in each language.
  defp find(typed, %__MODULE__{entries: entries}) do
    typed = normalize(typed)

    Enum.find(entries, fn {name, _, _} -> normalize(name) == typed end) ||
      Enum.find(entries, fn {_, aliases, _} -> typed in aliases end)
  end

  defp shown({name, _, _}), do: name
  defp shown(nil), do: nil

  defp matching(entries, typed) do
    query = normalize(typed)

    if query == "",
      do: [],
      else:
        for(
          {name, aliases, _} <- entries,
          Enum.any?(aliases, &String.contains?(&1, query)),
          do: {!Enum.any?(aliases, &String.starts_with?(&1, query)), name}
        )
        |> Enum.sort()
        |> Enum.map(&elem(&1, 1))
        |> Enum.uniq()
        |> Enum.take(6)
  end

  # An item only in another language's catalog has no name for this one: take any that has.
  defp sections_of(ingredients) do
    for(%{key: k, section_key: s} = i <- ingredients, k && s, do: i)
    |> Enum.group_by(& &1.section_key)
    |> Enum.map(fn {key, [first | _] = items} ->
      %{
        key: key,
        position: first.section_position,
        name: Enum.find_value(items, & &1.section_name)
      }
    end)
    |> Enum.sort_by(& &1.position)
    |> Enum.map(&Map.take(&1, [:key, :name]))
  end

  defp normalize(name), do: String.downcase(String.trim(name || ""))
end
