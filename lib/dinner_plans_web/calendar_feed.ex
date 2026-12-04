defmodule DinnerPlansWeb.CalendarFeed do
  @moduledoc """
  Planned dinners as iCalendar (RFC 5545): one all-day event per dinner,
  linking to its meal.
  """

  @doc "`dinners` are planned days with their meal loaded; `meal_url` turns a meal into its page's URL."
  def render(name, dinners, meal_url, now \\ DateTime.utc_now()) do
    stamp = Calendar.strftime(now, "%Y%m%dT%H%M%SZ")

    events =
      Enum.flat_map(dinners, fn day ->
        url = meal_url.(day.meal)

        [
          "BEGIN:VEVENT",
          "UID:#{day.id}@dinnerplans",
          "DTSTAMP:#{stamp}",
          "DTSTART;VALUE=DATE:#{ics_date(day.date)}",
          "DTEND;VALUE=DATE:#{ics_date(Date.add(day.date, 1))}",
          "SUMMARY:#{escape(day.meal.title)}",
          "URL:#{url}",
          "DESCRIPTION:#{escape(url)}",
          "TRANSP:TRANSPARENT",
          "END:VEVENT"
        ]
      end)

    ([
       "BEGIN:VCALENDAR",
       "VERSION:2.0",
       "PRODID:-//DinnerPlans//EN",
       "CALSCALE:GREGORIAN",
       "METHOD:PUBLISH",
       "X-WR-CALNAME:#{escape(name)}"
     ] ++ events ++ ["END:VCALENDAR"])
    |> Enum.map_join(&(fold(&1) <> "\r\n"))
  end

  defp ics_date(date), do: Calendar.strftime(date, "%Y%m%d")

  defp escape(text) do
    text
    |> String.replace("\\", "\\\\")
    |> String.replace(";", "\;")
    |> String.replace(",", "\\,")
    |> String.replace(~r/\r?\n/, "\\n")
  end

  # Lines longer than 75 bytes continue on the next line after a space, never splitting a character.
  defp fold(line) do
    line
    |> String.graphemes()
    |> Enum.chunk_while(
      {"", 75},
      fn g, {acc, limit} ->
        if byte_size(acc) + byte_size(g) > limit,
          do: {:cont, acc, {g, 74}},
          else: {:cont, {acc <> g, limit}}
      end,
      fn {acc, _} -> {:cont, acc, nil} end
    )
    |> Enum.join("\r\n ")
  end
end
