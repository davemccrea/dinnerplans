defmodule EasymealsWeb.WeekLive do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:picking, nil)
     |> assign(:send_failed, nil)
     |> assign(:lists, Kitchen.list_bring_lists!(query: [sort: :name]))
     |> stream(:choices, [])}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    monday = Date.beginning_of_week(parse_date(params["week"]) || Date.utc_today())

    {:noreply,
     socket
     |> assign(:page_title, gettext("Week"))
     |> assign(:monday, monday)
     |> assign(:picking, nil)
     |> assign(:send_failed, nil)
     |> assign(:skip_dates, [])
     |> assign(:skip_ingredients, [])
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

    socket
    |> assign(:days, days)
    |> assign(:shopping, Kitchen.shopping_list!(socket.assigns.monday, socket.assigns.skip_dates))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:week}>
      <div class="flex items-center justify-between gap-2">
        <.button
          id="previous-week"
          variant="ghost"
          class="btn-circle"
          patch={~p"/?week=#{Date.to_iso8601(Date.add(@monday, -7))}"}
          aria-label={gettext("Previous week")}
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.button>
        <h1 id="week-title" class="text-center text-lg font-semibold tracking-tight">
          {week_label(@monday)}
        </h1>
        <.button
          id="next-week"
          variant="ghost"
          class="btn-circle"
          patch={~p"/?week=#{Date.to_iso8601(Date.add(@monday, 7))}"}
          aria-label={gettext("Next week")}
        >
          <.icon name="hero-chevron-right" class="size-5" />
        </.button>
      </div>

      <ol id="days" class="menu w-full rounded-box border border-base-300">
        <li :for={{date, meal} <- @days} id={"day-#{date}"} class="flex-row items-center">
          <button
            phx-click="pick"
            phx-value-date={date}
            class={["grow gap-4 py-3", date == Date.utc_today() && "bg-base-200"]}
          >
            <span class="w-12 shrink-0 text-sm text-base-content/60">
              <span class="block font-medium text-base-content">{weekday(date)}</span>
              {date.day}
            </span>
            <span :if={meal} class="font-medium">{meal.title}</span>
            <span :if={!meal} class="text-base-content/40">{gettext("Choose dinner")}</span>
          </button>
          <.input
            :if={meal}
            type="checkbox"
            id={"shop-day-#{date}"}
            name="shop_day"
            checked={date not in @skip_dates}
            phx-click="toggle_day"
            phx-value-date={date}
            aria-label={gettext("Shop for %{meal}", meal: meal.title)}
            wrapper_class="px-3"
          />
        </li>
      </ol>

      <section :if={@shopping != []} id="shopping-list" class="space-y-4">
        <div class="flex items-center justify-between gap-4">
          <h2 class="text-lg font-semibold tracking-tight">{gettext("Shopping list")}</h2>
          <.button
            id="send-to-bring"
            variant="primary"
            phx-click="send"
            phx-disable-with={gettext("Sending…")}
          >
            {gettext("Send to Bring!")}
          </.button>
        </div>

        <div :if={@send_failed} id="send-failed" class="space-y-2">
          <div role="alert" class="alert alert-error alert-soft">
            <.icon name="hero-exclamation-circle" class="size-5" />
            <span>{@send_failed.reason}</span>
          </div>
          <.input
            type="textarea"
            id="shopping-text"
            name="shopping_text"
            label={gettext("Copy the list and paste it into Bring! by hand:")}
            value={@send_failed.text}
            readonly
            rows="8"
            class="textarea w-full font-mono"
          />
        </div>

        <div :for={group <- @shopping} id={"store-#{(group.store && group.store.uuid) || "none"}"}>
          <h3 class="mb-2 text-sm font-medium text-base-content/60">
            {(group.store && group.store.name) || gettext("No Bring! list yet")}
          </h3>
          <ul class="list rounded-box border border-base-300">
            <li
              :for={item <- group.items}
              id={"item-#{item.ingredient.id}"}
              class="list-row items-center py-2"
            >
              <.input
                type="checkbox"
                id={"shop-item-#{item.ingredient.id}"}
                name="shop_item"
                checked={item.ingredient.id not in @skip_ingredients}
                phx-click="toggle_item"
                phx-value-ingredient={item.ingredient.id}
                aria-label={gettext("Shop for %{ingredient}", ingredient: item.ingredient.name)}
                wrapper_class={nil}
              />
              <span class={[
                "list-col-grow truncate transition-opacity",
                item.ingredient.id in @skip_ingredients && "line-through opacity-40"
              ]}>
                {item.ingredient.name}
                <span :if={item.amount} class="text-base-content/60">{item.amount}</span>
              </span>
              <.form for={%{}} phx-change="set_store" id={"store-form-#{item.ingredient.id}"}>
                <.input type="hidden" name="ingredient" value={item.ingredient.id} />
                <.input
                  type="select"
                  name="store"
                  value={group.store && group.store.uuid}
                  options={Enum.map(@lists, &{&1.name, &1.uuid})}
                  aria-label={gettext("Shop")}
                  wrapper_class={nil}
                  class="select select-sm"
                />
              </.form>
            </li>
          </ul>
        </div>
      </section>

      <div
        :if={@picking}
        id="meal-picker"
        class="modal modal-open modal-bottom sm:modal-middle"
        phx-window-keydown="close_picker"
        phx-key="Escape"
      >
        <div class="modal-box flex max-h-[80vh] flex-col" phx-click-away="close_picker">
          <div class="mb-3 flex items-center justify-between">
            <h2 class="font-semibold">{weekday(@picking)} {@picking.day}</h2>
            <.button
              id="clear-day"
              variant="ghost"
              class="btn-sm hover:text-error"
              phx-click="choose"
              phx-value-meal=""
            >
              {gettext("Clear")}
            </.button>
          </div>
          <.form for={%{}} id="meal-search" phx-change="search" phx-submit="search">
            <.input
              type="search"
              name="q"
              value=""
              placeholder={gettext("Search meals")}
              autocomplete="off"
              phx-debounce="100"
              phx-mounted={JS.focus()}
              class="input w-full"
            />
          </.form>
          <ul id="choices" phx-update="stream" class="menu -mx-2 w-auto flex-nowrap overflow-y-auto">
            <li
              id="choices-empty"
              class="hidden px-2 py-6 text-center text-sm text-base-content/60 only:block"
            >
              {gettext("No meals found.")}
            </li>
            <li :for={{id, meal} <- @streams.choices} id={id}>
              <button phx-click="choose" phx-value-meal={meal.id}>{meal.title}</button>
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

  def handle_event("set_store", %{"ingredient" => id, "store" => uuid}, socket) do
    id |> Kitchen.get_ingredient!() |> Kitchen.set_ingredient_store!(uuid)
    {:noreply, load_week(socket)}
  end

  def handle_event("toggle_day", %{"date" => date}, socket) do
    socket = update(socket, :skip_dates, &toggle(&1, Date.from_iso8601!(date)))
    {:noreply, load_week(socket)}
  end

  def handle_event("toggle_item", %{"ingredient" => id}, socket) do
    {:noreply, update(socket, :skip_ingredients, &toggle(&1, id))}
  end

  def handle_event("send", _params, socket) do
    %{monday: monday, skip_dates: skip_dates, skip_ingredients: skip_ingredients} =
      socket.assigns

    socket =
      case Kitchen.send_to_bring(monday, skip_dates, skip_ingredients) do
        :ok ->
          socket |> assign(:send_failed, nil) |> put_flash(:info, gettext("Sent to Bring!"))

        {:error, error} ->
          assign(socket, :send_failed, %{
            reason: error_message(error),
            text: as_text(socket.assigns.shopping, skip_ingredients)
          })
      end

    {:noreply, socket}
  end

  defp toggle(list, value),
    do: if(value in list, do: List.delete(list, value), else: [value | list])

  defp search(socket, q) do
    stream(socket, :choices, Kitchen.search_meals!(q), reset: true)
  end

  # The list as plain text, to paste into Bring! by hand.
  defp as_text(groups, skip_ingredients) do
    groups
    |> Enum.map(fn group ->
      %{group | items: Enum.reject(group.items, &(&1.ingredient.id in skip_ingredients))}
    end)
    |> Enum.reject(&(&1.items == []))
    |> Enum.map_join("\n\n", fn group ->
      lines =
        Enum.map(group.items, fn item ->
          Enum.join(Enum.reject([item.ingredient.name, item.amount], &is_nil/1), " – ")
        end)

      Enum.join([(group.store && group.store.name) || "?" | lines], "\n")
    end)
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
