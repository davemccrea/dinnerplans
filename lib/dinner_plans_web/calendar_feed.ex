defmodule DinnerPlansWeb.CalendarFeed do
  @moduledoc """
  Planned dinners as iCalendar (RFC 5545): one all-day event per day, titled with its
  meals and linking to the first.
  """

  @doc "`dinners` are planned days with their meal loaded, sorted by date; `meal_url` turns a meal into its page's URL."
  def render(name, dinners, meal_url, now \\ DateTime.utc_now()) do
    stamp = Calendar.strftime(now, "%Y%m%dT%H%M%SZ")

    events =
      dinners
      |> Enum.chunk_by(& &1.date)
      |> Enum.flat_map(fn [day | _] = meals ->
        urls = Enum.map(meals, &meal_url.(&1.meal))

        [
          "BEGIN:VEVENT",
          "UID:#{day.id}@dinnerplans",
          "DTSTAMP:#{stamp}",
          "DTSTART;VALUE=DATE:#{ics_date(day.date)}",
          "DTEND;VALUE=DATE:#{ics_date(Date.add(day.date, 1))}",
          "SUMMARY:#{escape(Enum.map_join(meals, " & ", & &1.meal.title))}",
          "URL:#{hd(urls)}",
          "DESCRIPTION:#{escape(Enum.join(urls, "\n"))}",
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
