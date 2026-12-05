defmodule DinnerPlans.Kitchen.VocabularyTest do
  use ExUnit.Case, async: true

  alias DinnerPlans.Kitchen.Vocabulary

  # As loaded for an English-speaking actor: `name` is the shown one.
  defp ingredient(attrs) do
    Map.merge(
      %{
        key: nil,
        names: %{},
        custom_name: nil,
        leave_off: false,
        icon_key: nil,
        section_key: nil,
        section_name: nil,
        section_position: nil
      },
      attrs
    )
  end

  setup do
    vocabulary =
      Vocabulary.new([
        ingredient(%{
          name: "Onions",
          key: "Zwiebeln",
          names: %{"en-GB" => "Onions", "sv-SE" => "Lök"},
          leave_off: true,
          section_key: "Obst & Gemüse",
          section_name: "Fruits & Vegetables",
          section_position: 1
        }),
        ingredient(%{
          name: "Salt",
          key: "Salz",
          names: %{"en-GB" => "Salt", "sv-SE" => "Salt"},
          section_key: "Zutaten & Gewürze",
          section_name: "Ingredients & Spices",
          section_position: 2
        }),
        ingredient(%{
          name: "Gochujang",
          custom_name: "Gochujang",
          section_key: "Zutaten & Gewürze",
          section_name: "Ingredients & Spices"
        })
      ])

    %{vocabulary: vocabulary}
  end

  test "a typed name in either language and any case resolves to the shown name", %{vocabulary: v} do
    assert Vocabulary.resolve(v, " lök ") == "Onions"
    assert Vocabulary.resolve(v, "GOCHUJANG") == "Gochujang"
    assert Vocabulary.resolve(v, "Leeks") == nil
  end

  test "have at home matches the other language too", %{vocabulary: v} do
    assert Vocabulary.leave_off?(v, "Lök")
    refute Vocabulary.leave_off?(v, "Salt")
    assert Vocabulary.leave_off_names(v) == ["Onions"]
  end

  test "matches start-of-name first, in any language; suggestions flag near misses", %{
    vocabulary: v
  } do
    assert Vocabulary.matches(v, "o") == ["Onions", "Gochujang"]
    assert Vocabulary.matches(v, "lö") == ["Onions"]
    assert Vocabulary.matches(v, " ") == []
    assert Vocabulary.suggestion(v, "Onoins") == "Onions"
    assert Vocabulary.suggestion(v, "onions") == nil
  end

  test "custom names, looks, sections and catalog keys", %{vocabulary: v} do
    assert Vocabulary.custom?(v, "Gochujang")
    refute Vocabulary.custom?(v, "lök")
    assert Vocabulary.look(v, "gochujang") == %{section_name: "Ingredients & Spices"}
    assert Vocabulary.look(v, "Onions") == nil

    assert Vocabulary.sections(v) == [
             %{key: "Obst & Gemüse", name: "Fruits & Vegetables"},
             %{key: "Zutaten & Gewürze", name: "Ingredients & Spices"}
           ]

    assert Vocabulary.section_position(v, "Lök") == 1
    assert Vocabulary.catalog_key(v, "lök") == "Zwiebeln"
    assert Vocabulary.section_key(v, "Ingredients & Spices") == "Zutaten & Gewürze"
    assert Vocabulary.catalog_name(v, "Salz") == "Salt"
    assert [%{key: "Zwiebeln"}] = Vocabulary.catalog_matches(v, "lö")
  end
end
