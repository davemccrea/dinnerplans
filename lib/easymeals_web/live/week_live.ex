defmodule EasymealsWeb.WeekLive do
  @moduledoc """
  The week in two steps: plan a dinner, and maybe a lunch, for each day, then shop:
  the chosen meals' ingredients and the staples in one list per shop, sent to Bring! in one go.
  Today's dinner sits on top, for the evening "what's for dinner?" look.
  """
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, gettext("Week"))
     |> assign(:lists, Kitchen.list_bring_lists!(query: [sort: :name]))
     |> assign(:staples_count, length(Kitchen.list_staples!()))
     |> assign(:query, "")
     |> stream(:choices, [])}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    monday = Date.beginning_of_week(parse_date(params["week"]) || Date.utc_today())

    {:noreply,
     socket
     |> assign(
       monday: monday,
       step: :plan,
       picking: nil,
       reviewing: false,
       send_failed: nil,
       skip_planned: [],
       skip_ingredients: [],
       include_staples: true
     )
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
    %{monday: monday, skip_planned: skip_planned, include_staples: include_staples} =
      socket.assigns

    planned = Kitchen.list_week!(monday, load: :meal)
    meals = Map.new(planned, &{{&1.date, &1.slot}, &1.meal})

    days =
      for i <- 0..6, date = Date.add(monday, i) do
        %{date: date, lunch: meals[{date, :lunch}], dinner: meals[{date, :dinner}]}
      end

    socket
    |> assign(:days, days)
    # The planned meals to choose from in Shop, lunch before dinner.
    |> assign(
      :on_menu,
      planned
      |> Enum.filter(& &1.meal)
      |> Enum.sort_by(&{Date.to_iso8601(&1.date), &1.slot == :dinner})
    )
    |> assign(:shopping, Kitchen.shopping_list!(monday, skip_planned, include_staples))
    |> assign(:sent_week, Kitchen.get_sent_week!(monday))
    |> assign(:tonight, tonights_dinner(days))
  end

  defp tonights_dinner(days) do
    case Enum.find(days, &(&1.date == Date.utc_today())) do
      %{dinner: %{} = meal} -> Kitchen.get_meal!(meal.id, load: [files: []])
      _ -> nil
    end
  end

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns,
        planned: Enum.count(assigns.days, & &1.dinner),
        to_send: to_send(assigns.shopping, assigns.skip_ingredients),
        picked: assigns.picking && planned_meal(assigns.days, assigns.picking)
      )

    ~H"""
    <Layouts.app flash={@flash} active={:week}>
      <div class="flex items-center justify-between gap-2">
        <.button
          id="previous-week"
          variant="ghost"
          class="btn-circle"
          patch={week_path(Date.add(@monday, -7))}
          aria-label={gettext("Previous week")}
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.button>
        <div class="text-center">
          <h1 id="week-title" class="text-lg font-semibold tracking-tight">
            {relative_week(@monday)}
          </h1>
          <p class="text-xs text-base-content/50">
            {week_label(@monday)}
            <.link
              :if={@monday != Date.beginning_of_week(Date.utc_today())}
              id="this-week"
              patch={week_path(Date.utc_today())}
              class="link ml-1"
            >
              {gettext("Back to today")}
            </.link>
          </p>
        </div>
        <.button
          id="next-week"
          variant="ghost"
          class="btn-circle"
          patch={week_path(Date.add(@monday, 7))}
          aria-label={gettext("Next week")}
        >
          <.icon name="hero-chevron-right" class="size-5" />
        </.button>
      </div>

      <.tonight :if={@tonight} meal={@tonight} />

      <div role="tablist" class="tabs tabs-box grid grid-cols-2">
        <button
          id="plan-tab"
          role="tab"
          aria-selected={to_string(@step == :plan)}
          phx-click="step"
          phx-value-step="plan"
          class={["tab gap-1", @step == :plan && "tab-active"]}
        >
          {gettext("Plan")} <span class="text-xs opacity-60">{@planned}/7</span>
        </button>
        <button
          id="shop-tab"
          role="tab"
          aria-selected={to_string(@step == :shop)}
          phx-click="step"
          phx-value-step="shop"
          class={["tab gap-1", @step == :shop && "tab-active"]}
        >
          {gettext("Shop")}
          <.icon :if={@sent_week} name="hero-check-circle-mini" class="size-4 text-success" />
          <span :if={!@sent_week} class="text-xs opacity-60">{@to_send}</span>
        </button>
      </div>

      <div :if={@step == :plan} id="plan-step" class="space-y-4 pb-24">
        <div class="space-y-1">
          <progress
            class={["progress w-full", (@planned == 7 && "progress-success") || "progress-primary"]}
            value={@planned}
            max="7"
            aria-label={gettext("%{count} of 7 dinners planned", count: @planned)}
          />
          <p
            :if={@planned == 7}
            id="week-sorted"
            phx-mounted={
              JS.transition(
                {"ease-out duration-500", "opacity-0 -translate-y-1", "opacity-100 translate-y-0"}
              )
            }
            class="flex items-center gap-1 text-sm font-medium text-success"
          >
            <.icon name="hero-sparkles-mini" class="size-4" /> {gettext("Week sorted.")}
          </p>
        </div>

        <div id="days" class="grid grid-cols-2 gap-2">
          <div
            :for={day <- @days}
            id={"day-#{day.date}"}
            class={[
              "relative flex min-h-28 flex-col gap-1 rounded-box p-3 last:col-span-2",
              (day.dinner && "bg-base-200") || "border-2 border-dashed border-base-300"
            ]}
          >
            <span class={[
              "pr-6 text-xs font-medium uppercase tracking-wider",
              (day.date == Date.utc_today() && "font-semibold text-info") || "text-base-content/50"
            ]}>
              {weekday(day.date)} {day.date.day}
              <span :if={day.date == Date.utc_today()}>· {gettext("today")}</span>
            </span>
            <div class="flex min-w-0 items-center gap-1 text-sm text-base-content/50">
              <button
                id={"pick-#{day.date}-lunch"}
                phx-click="pick"
                phx-value-date={day.date}
                phx-value-slot="lunch"
                class="flex min-w-0 items-center gap-1 text-left transition-colors hover:text-base-content"
              >
                <span :if={day.lunch} class="truncate">
                  {gettext("Lunch:")} <span class="text-base-content/80">{day.lunch.title}</span>
                </span>
                <span :if={!day.lunch} class="flex items-center gap-1">
                  <.icon name="hero-plus-micro" class="size-3" /> {gettext("Lunch")}
                </span>
              </button>
              <.clear_button :if={day.lunch} date={day.date} slot={:lunch} />
            </div>
            <button
              id={"pick-#{day.date}-dinner"}
              phx-click="pick"
              phx-value-date={day.date}
              phx-value-slot="dinner"
              class="flex grow items-end pr-6 text-left transition hover:opacity-70 active:scale-[0.98]"
            >
              <span :if={day.dinner} class="line-clamp-2 font-semibold leading-snug">
                {day.dinner.title}
              </span>
              <span :if={!day.dinner} class="flex items-center gap-1 text-sm text-base-content/40">
                <.icon name="hero-plus-mini" class="size-4" /> {gettext("Choose dinner")}
              </span>
            </button>
            <.clear_button
              :if={day.dinner}
              date={day.date}
              slot={:dinner}
              class="absolute top-2 right-2"
            />
          </div>
        </div>

        <.sticky_bar>
          <.button
            id="to-shop"
            variant="primary"
            class="w-full"
            phx-click="step"
            phx-value-step="shop"
          >
            {gettext("Next: shopping list")}
            <.icon name="hero-arrow-right-mini" class="size-4" />
          </.button>
        </.sticky_bar>
      </div>

      <div
        :if={@step == :shop && @sent_week && !@reviewing}
        id="sent"
        class="space-y-4 py-6 text-center"
      >
        <div
          phx-mounted={
            JS.transition({"ease-out duration-500", "opacity-0 scale-50", "opacity-100 scale-100"})
          }
          class="mx-auto flex size-20 items-center justify-center rounded-full bg-success text-success-content"
        >
          <.icon name="hero-check" class="size-10" />
        </div>
        <h2 class="text-2xl font-semibold tracking-tight">
          {ngettext("1 item sent to Bring!", "%{count} items sent to Bring!", @sent_week.item_count)}
        </h2>
        <p class="text-base-content/60"><.sent_at id="sent-at" at={@sent_week.sent_at} /></p>
        <div class="flex justify-center gap-2">
          <.button phx-click="step" phx-value-step="plan">{gettext("Back to the plan")}</.button>
          <.button id="review-list" variant="ghost" phx-click="review">
            {gettext("Review the list")}
          </.button>
        </div>
      </div>

      <div :if={@step == :shop && (!@sent_week || @reviewing)} id="shop-step" class="space-y-5 pb-24">
        <div>
          <div class="mb-2 flex items-baseline justify-between">
            <p class="text-sm font-medium text-base-content/60">{gettext("What's going in")}</p>
            <.link navigate={~p"/staples"} id="edit-staples" class="link text-sm text-base-content/60">
              {gettext("Edit staples")}
            </.link>
          </div>
          <div class="flex flex-wrap gap-2">
            <.chip
              :for={planned <- @on_menu}
              id={"shop-#{planned.date}-#{planned.slot}"}
              on={planned.id not in @skip_planned}
              phx-click="toggle_planned"
              phx-value-id={planned.id}
            >
              {weekday(planned.date)}{if planned.slot == :lunch, do: " " <> gettext("lunch")} · {planned.meal.title}
            </.chip>
            <.chip
              :if={@staples_count > 0}
              id="shop-staples"
              on={@include_staples}
              phx-click="toggle_staples"
            >
              <.icon name="hero-star-mini" class="size-4" />
              {gettext("Staples")} · {@staples_count}
            </.chip>
          </div>
        </div>

        <div :if={@sent_week} role="status" class="alert alert-soft text-sm">
          <.icon name="hero-check-circle" class="size-5 text-success" />
          <span>
            {ngettext("Sent 1 item", "Sent %{count} items", @sent_week.item_count)}
            <.sent_at id="sent-at-note" at={@sent_week.sent_at} />. {gettext(
              "Sending again adds any changes."
            )}
          </span>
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

        <p :if={@shopping == []} id="nothing-to-buy" class="py-8 text-center text-base-content/50">
          {gettext("Nothing to buy yet. Plan a dinner or add some staples.")}
        </p>

        <div :for={group <- @shopping} id={"store-#{(group.store && group.store.uuid) || "none"}"}>
          <h3 class="mb-2 text-sm font-medium text-base-content/60">
            {(group.store && group.store.name) || gettext("No Bring! list yet")}
          </h3>
          <ul class="list rounded-box border border-base-300">
            <li
              :for={item <- group.items}
              id={"item-#{item.ingredient.id}"}
              class="list-row items-center py-1.5"
            >
              <label class="list-col-grow flex min-w-0 cursor-pointer items-center gap-3">
                <input
                  type="checkbox"
                  id={"shop-item-#{item.ingredient.id}"}
                  class="checkbox checkbox-sm"
                  checked={item.ingredient.id not in @skip_ingredients}
                  phx-click="toggle_item"
                  phx-value-ingredient={item.ingredient.id}
                />
                <span class={[
                  "truncate transition-opacity",
                  item.ingredient.id in @skip_ingredients && "line-through opacity-40"
                ]}>
                  {item.ingredient.name}
                  <span :if={item.amount} class="text-sm text-base-content/50">· {item.amount}</span>
                </span>
                <span :if={item.staple?} class="badge badge-ghost badge-xs shrink-0">
                  {gettext("staple")}
                </span>
              </label>
              <div class="dropdown dropdown-end">
                <div
                  tabindex="0"
                  role="button"
                  class="btn btn-ghost btn-xs btn-square text-base-content/40"
                  aria-label={gettext("Move %{name} to another shop", name: item.ingredient.name)}
                >
                  <.icon name="hero-ellipsis-horizontal-mini" class="size-4" />
                </div>
                <ul
                  tabindex="0"
                  class="dropdown-content menu z-30 w-44 rounded-box bg-base-100 p-1 shadow-lg"
                >
                  <li class="menu-title">{gettext("Buy at")}</li>
                  <li :for={list <- @lists}>
                    <button
                      id={"move-#{item.ingredient.id}-#{list.uuid}"}
                      phx-click="set_store"
                      phx-value-ingredient={item.ingredient.id}
                      phx-value-store={list.uuid}
                      class={group.store && group.store.uuid == list.uuid && "menu-active"}
                    >
                      {list.name}
                    </button>
                  </li>
                </ul>
              </div>
            </li>
          </ul>
        </div>

        <.sticky_bar :if={@to_send > 0}>
          <.button
            id="send-to-bring"
            variant="primary"
            class="w-full"
            phx-click="send"
            phx-disable-with={gettext("Sending…")}
          >
            {if @sent_week,
              do: ngettext("Send 1 item again", "Send %{count} items again", @to_send),
              else: ngettext("Send 1 item to Bring!", "Send %{count} items to Bring!", @to_send)}
          </.button>
        </.sticky_bar>
      </div>

      <div
        :if={@picking}
        id="meal-picker"
        class="modal modal-open modal-bottom sm:modal-middle"
        phx-window-keydown="close_picker"
        phx-key="Escape"
      >
        <div class="modal-box flex max-h-[80vh] flex-col" phx-click-away="close_picker">
          <div class="mb-3 flex items-center justify-between gap-2">
            <div class="min-w-0">
              <h2 class="font-semibold">
                {weekday(@picking.date)} {@picking.date.day} · {slot_label(@picking.slot)}
              </h2>
              <p :if={@picked} class="truncate text-xs text-base-content/50">
                {gettext("Now: %{meal}", meal: @picked.title)}
              </p>
            </div>
          </div>
          <.form for={%{}} id="meal-search" phx-change="search" phx-submit="search">
            <.input
              type="search"
              name="q"
              value={@query}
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
              class="hidden px-2 py-4 text-center text-sm text-base-content/60 only:block"
            >
              {gettext("No meals found.")}
            </li>
            <li :for={{id, meal} <- @streams.choices} id={id}>
              <button phx-click="choose" phx-value-meal={meal.id} class="justify-between">
                {meal.title}
                <.icon
                  :if={@picked && meal.id == @picked.id}
                  name="hero-check-mini"
                  class="size-4 text-success"
                />
              </button>
            </li>
          </ul>
          <.link
            :if={String.trim(@query) != ""}
            id="add-meal"
            navigate={~p"/meals/new?#{[title: String.trim(@query)]}"}
            class="btn btn-ghost btn-sm mt-1 justify-start"
          >
            <.icon name="hero-plus-mini" class="size-4" />
            {gettext("Add “%{title}” as a new meal", title: String.trim(@query))}
          </.link>
        </div>
      </div>

      <script :type={Phoenix.LiveView.ColocatedHook} name=".LocalTime">
        // The server only knows UTC; show the send time in the phone's own time zone.
        export default {
          mounted() { this.format() },
          updated() { this.format() },
          format() {
            const at = new Date(this.el.dateTime)
            this.el.textContent = at.toLocaleString([], {weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit"})
          }
        }
      </script>
    </Layouts.app>
    """
  end

  attr :meal, :map, required: true

  defp tonight(assigns) do
    ~H"""
    <section id="tonight" class="card bg-primary text-primary-content">
      <div class="card-body gap-3 p-5">
        <p class="text-xs font-medium uppercase tracking-wider opacity-70">{gettext("Tonight")}</p>
        <h2 class="text-2xl font-semibold tracking-tight">{@meal.title}</h2>
        <div :if={@meal.links != [] or @meal.files != []} class="flex flex-wrap gap-2">
          <a
            :for={link <- @meal.links}
            href={link}
            target="_blank"
            rel="noopener noreferrer"
            class="btn btn-sm"
          >
            <.icon name="hero-book-open-mini" class="size-4" /> {URI.parse(link).host}
          </a>
          <a
            :for={file <- @meal.files}
            href={~p"/files/#{file.id}"}
            target="_blank"
            class="btn btn-sm"
          >
            <.icon name="hero-document-text-mini" class="size-4" /> {file.filename}
          </a>
        </div>
        <.link navigate={~p"/meals/#{@meal}"} class="link text-sm opacity-80">
          {gettext("Ingredients and notes")}
        </.link>
      </div>
    </section>
    """
  end

  attr :date, Date, required: true
  attr :slot, :atom, required: true
  attr :class, :string, default: nil

  defp clear_button(assigns) do
    ~H"""
    <button
      id={"clear-#{@date}-#{@slot}"}
      phx-click="clear"
      phx-value-date={@date}
      phx-value-slot={@slot}
      class={[
        "btn btn-ghost btn-xs btn-circle shrink-0 text-base-content/40 hover:text-error",
        @class
      ]}
      aria-label={
        gettext("Clear %{day}'s %{slot}",
          day: weekday(@date),
          slot: String.downcase(slot_label(@slot))
        )
      }
    >
      <.icon name="hero-x-mark-mini" class="size-4" />
    </button>
    """
  end

  attr :id, :string, required: true
  attr :on, :boolean, required: true
  attr :rest, :global
  slot :inner_block, required: true

  defp chip(assigns) do
    ~H"""
    <button
      id={@id}
      aria-pressed={to_string(@on)}
      class={[
        "btn btn-sm rounded-full transition",
        (@on && "btn-soft btn-primary") || "btn-ghost line-through opacity-50"
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :id, :string, required: true
  attr :at, DateTime, required: true

  defp sent_at(assigns) do
    ~H"""
    <time id={@id} phx-hook=".LocalTime" datetime={DateTime.to_iso8601(@at)}>
      {Calendar.strftime(@at, "%a %-d %b, %H:%M UTC")}
    </time>
    """
  end

  slot :inner_block, required: true

  defp sticky_bar(assigns) do
    ~H"""
    <div class="fixed inset-x-0 bottom-0 z-20 px-4 pb-[max(1rem,env(safe-area-inset-bottom))]">
      <div class="mx-auto max-w-2xl rounded-box bg-base-100/90 p-2 shadow-lg backdrop-blur">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("step", %{"step" => step}, socket) when step in ~w(plan shop) do
    {:noreply, assign(socket, step: String.to_existing_atom(step), reviewing: false)}
  end

  def handle_event("review", _params, socket), do: {:noreply, assign(socket, :reviewing, true)}

  def handle_event("pick", %{"date" => date, "slot" => slot}, socket) do
    picking = %{date: Date.from_iso8601!(date), slot: parse_slot(slot)}
    {:noreply, socket |> assign(:picking, picking) |> search("")}
  end

  def handle_event("search", %{"q" => q}, socket), do: {:noreply, search(socket, q)}

  def handle_event("close_picker", _params, socket), do: {:noreply, assign(socket, :picking, nil)}

  def handle_event("choose", %{"meal" => meal_id}, socket) do
    %{date: date, slot: slot} = socket.assigns.picking
    Kitchen.plan_day!(date, meal_id, slot)
    {:noreply, socket |> assign(:picking, nil) |> load_week()}
  end

  def handle_event("clear", %{"date" => date, "slot" => slot}, socket) do
    Kitchen.plan_day!(Date.from_iso8601!(date), nil, parse_slot(slot))
    {:noreply, load_week(socket)}
  end

  def handle_event("set_store", %{"ingredient" => id, "store" => uuid}, socket) do
    id |> Kitchen.get_ingredient!() |> Kitchen.set_ingredient_store!(uuid)
    {:noreply, load_week(socket)}
  end

  def handle_event("toggle_planned", %{"id" => id}, socket) do
    {:noreply, socket |> update(:skip_planned, &toggle(&1, id)) |> load_week()}
  end

  def handle_event("toggle_staples", _params, socket) do
    {:noreply, socket |> update(:include_staples, &(!&1)) |> load_week()}
  end

  def handle_event("toggle_item", %{"ingredient" => id}, socket) do
    {:noreply, update(socket, :skip_ingredients, &toggle(&1, id))}
  end

  def handle_event("send", _params, socket) do
    %{
      monday: monday,
      skip_planned: skip_planned,
      skip_ingredients: skip_ingredients,
      include_staples: include_staples
    } = socket.assigns

    socket =
      case Kitchen.send_to_bring(monday, skip_planned, skip_ingredients, include_staples) do
        :ok ->
          socket |> assign(send_failed: nil, reviewing: false) |> load_week()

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

  defp planned_meal(days, %{date: date, slot: slot}),
    do: days |> Enum.find(&(&1.date == date)) |> Map.fetch!(slot)

  defp parse_slot("lunch"), do: :lunch
  defp parse_slot("dinner"), do: :dinner

  defp slot_label(:lunch), do: gettext("Lunch")
  defp slot_label(:dinner), do: gettext("Dinner")

  defp to_send(groups, skip),
    do:
      Enum.sum_by(groups, fn group -> Enum.count(group.items, &(&1.ingredient.id not in skip)) end)

  defp search(socket, q) do
    socket
    |> assign(:query, q)
    |> stream(:choices, Kitchen.search_meals!(q), reset: true)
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

  defp week_path(date), do: ~p"/?week=#{Date.to_iso8601(Date.beginning_of_week(date))}"

  defp relative_week(monday) do
    case Date.diff(monday, Date.beginning_of_week(Date.utc_today())) do
      0 -> gettext("This week")
      7 -> gettext("Next week")
      -7 -> gettext("Last week")
      _ -> week_label(monday)
    end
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
