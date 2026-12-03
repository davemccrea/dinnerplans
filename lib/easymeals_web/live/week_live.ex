defmodule EasymealsWeb.WeekLive do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket |> assign(:picking, nil) |> stream(:choices, [])}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    monday = Date.beginning_of_week(parse_date(params["week"]) || Date.utc_today())

    {:noreply,
     socket
     |> assign(:page_title, gettext("Week"))
     |> assign(:monday, monday)
     |> assign(:picking, nil)
     |> load_week()}
  end

  defp parse_date(nil), do: nil

  defp parse_date(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp load_week(socket) do
    planned = Map.new(Kitchen.list_week!(socket.assigns.monday, load: :meal), &{&1.date, &1.meal})
    days = for i <- 0..6, date = Date.add(socket.assigns.monday, i), do: {date, planned[date]}
    assign(socket, :days, days)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="flex items-center justify-between gap-2">
        <.link
          id="previous-week"
          patch={~p"/?week=#{Date.to_iso8601(Date.add(@monday, -7))}"}
          aria-label={gettext("Previous week")}
          class="grid size-10 place-items-center rounded-full transition hover:bg-base-200"
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.link>
        <h1 id="week-title" class="text-center text-lg font-semibold tracking-tight">
          {week_label(@monday)}
        </h1>
        <.link
          id="next-week"
          patch={~p"/?week=#{Date.to_iso8601(Date.add(@monday, 7))}"}
          aria-label={gettext("Next week")}
          class="grid size-10 place-items-center rounded-full transition hover:bg-base-200"
        >
          <.icon name="hero-chevron-right" class="size-5" />
        </.link>
      </div>

      <ol
        id="days"
        class="divide-y divide-base-300 overflow-hidden rounded-2xl border border-base-300"
      >
        <li :for={{date, meal} <- @days} id={"day-#{date}"}>
          <button
            phx-click="pick"
            phx-value-date={date}
            class={[
              "flex w-full items-center gap-4 px-4 py-3 text-left transition hover:bg-base-200",
              date == Date.utc_today() && "bg-base-200/60"
            ]}
          >
            <span class="w-12 shrink-0 text-sm text-base-content/60">
              <span class="block font-medium text-base-content">{weekday(date)}</span>
              {date.day}
            </span>
            <span :if={meal} class="font-medium">{meal.title}</span>
            <span :if={!meal} class="text-base-content/40">{gettext("Choose dinner")}</span>
          </button>
        </li>
      </ol>

      <div
        :if={@picking}
        id="meal-picker"
        class="fixed inset-0 z-20 flex items-end justify-center bg-black/30 sm:items-center"
        phx-window-keydown="close_picker"
        phx-key="Escape"
      >
        <div
          class="flex max-h-[80vh] w-full max-w-md flex-col rounded-t-3xl bg-base-100 p-4 shadow-xl sm:rounded-3xl"
          phx-click-away="close_picker"
        >
          <div class="mb-3 flex items-center justify-between">
            <h2 class="font-semibold">{weekday(@picking)} {@picking.day}</h2>
            <button
              id="clear-day"
              phx-click="choose"
              phx-value-meal=""
              class="text-sm text-base-content/60 transition hover:text-error"
            >
              {gettext("Clear")}
            </button>
          </div>
          <form id="meal-search" phx-change="search" phx-submit="search">
            <input
              name="q"
              placeholder={gettext("Search meals")}
              autocomplete="off"
              phx-debounce="100"
              phx-mounted={JS.focus()}
              class="mb-2 w-full rounded-xl border border-base-300 bg-base-100 px-4 py-2.5 outline-none focus:border-base-content/40"
            />
          </form>
          <ul id="choices" phx-update="stream" class="-mx-2 overflow-y-auto">
            <li
              id="choices-empty"
              class="hidden px-2 py-6 text-center text-sm text-base-content/60 only:block"
            >
              {gettext("No meals found.")}
            </li>
            <li :for={{id, meal} <- @streams.choices} id={id}>
              <button
                phx-click="choose"
                phx-value-meal={meal.id}
                class="w-full rounded-xl px-3 py-2.5 text-left transition hover:bg-base-200"
              >
                {meal.title}
              </button>
            </li>
          </ul>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("pick", %{"date" => date}, socket) do
    {:noreply, socket |> assign(:picking, Date.from_iso8601!(date)) |> search("")}
  end

  def handle_event("search", %{"q" => q}, socket), do: {:noreply, search(socket, q)}

  def handle_event("close_picker", _params, socket), do: {:noreply, assign(socket, :picking, nil)}

  def handle_event("choose", %{"meal" => meal_id}, socket) do
    Kitchen.plan_day!(socket.assigns.picking, if(meal_id != "", do: meal_id))
    {:noreply, socket |> assign(:picking, nil) |> load_week()}
  end

  defp search(socket, q) do
    q = String.downcase(String.trim(q))

    meals =
      Kitchen.list_meals!(query: [sort: :title])
      |> Enum.filter(&String.contains?(String.downcase(&1.title), q))

    stream(socket, :choices, meals, reset: true)
  end

  defp weekday(date) do
    Enum.at(
      [
        gettext("Mon"),
        gettext("Tue"),
        gettext("Wed"),
        gettext("Thu"),
        gettext("Fri"),
        gettext("Sat"),
        gettext("Sun")
      ],
      Date.day_of_week(date) - 1
    )
  end

  defp week_label(monday) do
    sunday = Date.add(monday, 6)
    gettext("%{from} – %{to}", from: short_date(monday), to: short_date(sunday))
  end

  defp short_date(date), do: "#{date.day}/#{date.month}"
end
