defmodule DinnerPlansWeb.WeekLive do
  @moduledoc """
  The week in two steps: plan each day's dinner (one or more meals, or eating out), then shop:
  the chosen meals' ingredients and the always-add items in one list per shop, sent to Bring! in one go.
  Today's dinner sits on top, for the evening "what's for dinner?" look.
  """
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.ShoppingList

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)

    {:ok,
     socket
     # The checks pop in once: whatever's clicked next after a send drops the class.
     |> attach_hook(:settle_sent, :handle_event, fn _event, _params, socket ->
       {:cont, assign(socket, :just_sent, false)}
     end)
     |> assign(:all, false)
     |> load_household()
     |> search("")}
  end

  # Our own change, already shown by the event that made it: reloading everything again
  # would queue every quick tick behind a full reload.
  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{payload: %{from: from}}, socket) when from == self(),
    do: {:noreply, socket}

  # The rest of the household changed something (their ticks included): show it.
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket) do
    {:noreply,
     socket |> load_household() |> load_review() |> load_week() |> search(socket.assigns.query)}
  end

  defp load_household(socket) do
    scope = socket.assigns.current_scope

    socket
    |> assign(:lists, Kitchen.list_bring_lists!(query: [sort: :name], scope: scope))
    |> assign(:always_add_count, length(Kitchen.list_always_add!(scope: scope)))
  end

  @impl true
  def handle_params(params, _uri, socket) do
    monday = Date.beginning_of_week(parse_date(params["week"]) || today())

    socket =
      assign(socket,
        step: if(params["step"] == "groceries", do: :shop, else: :plan),
        just_sent: false
      )

    # Switching step keeps what's ticked; another week brings its own ticks.
    if socket.assigns[:monday] == monday do
      {:noreply, socket}
    else
      {:noreply,
       socket
       |> assign(
         monday: monday,
         picking: nil,
         toggling: false,
         send_failed: nil
       )
       |> load_review()
       |> load_week()}
    end
  end

  # What's ticked is kept per week, so leaving the page (or another device) keeps it.
  defp load_review(socket) do
    review = Kitchen.get_week_review!(socket.assigns.monday, scope: socket.assigns.current_scope)

    assign(socket,
      skip_planned: (review && review.skip_planned) || [],
      toggled: (review && review.toggled) || [],
      include_always_add: (review && review.include_always_add) || false
    )
  end

  defp save_review(socket) do
    socket.assigns
    |> Map.take([:monday, :skip_planned, :toggled, :include_always_add])
    |> Kitchen.save_week_review!(scope: socket.assigns.current_scope)

    socket
  end

  defp parse_date(nil), do: nil

  defp parse_date(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp load_week(socket) do
    %{monday: monday, skip_planned: skip_planned, include_always_add: include_always_add} =
      socket.assigns

    scope = socket.assigns.current_scope
    planned = Kitchen.list_week!(monday, load: :meal, scope: scope)
    # A day's dinners: its meals in the order added, one eating out, or none.
    by_date = Enum.group_by(planned, & &1.date)

    days =
      for i <- 0..6, date = Date.add(monday, i), do: %{date: date, dinners: by_date[date] || []}

    socket
    |> assign(:days, days)
    # The planned dinners to choose from in Groceries.
    |> assign(
      :on_menu,
      Enum.filter(planned, & &1.meal)
    )
    |> assign(
      :shopping,
      Kitchen.shopping_list!(
        monday,
        %{skip_planned: skip_planned, include_always_add: include_always_add},
        scope: scope
      )
    )
    |> assign(:sent_week, Kitchen.get_sent_week!(monday, scope: scope))
    |> assign(:tonight, tonights_dinner(days, scope))
  end

  defp tonights_dinner(days, scope) do
    case Enum.find(days, &(&1.date == today())) do
      %{dinners: [%{eating_out: true} | _]} ->
        :eating_out

      %{dinners: [_ | _] = dinners} ->
        Enum.map(dinners, &Kitchen.get_meal!(&1.meal_id, load: [files: []], scope: scope))

      _ ->
        nil
    end
  end

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns,
        planned: Enum.count(assigns.days, &(&1.dinners != [])),
        to_send: ShoppingList.to_send(assigns.shopping, assigns.toggled),
        on_day: assigns.picking && dinners_on(assigns.days, assigns.picking)
      )

    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:week}>
      <div class="flex items-center justify-between gap-2">
        <.button
          id="previous-week"
          variant="ghost"
          class="btn-circle"
          patch={week_path(Date.add(@monday, -7), @step)}
          data-transition="previous"
          aria-label={gettext("Previous week")}
        >
          <.icon name="hero-chevron-left" class="size-5" />
        </.button>
        <div class="text-center">
          <h1 id="week-title" class="text-lg font-semibold tracking-tight">
            {relative_week(@monday)}
          </h1>
          <p class="text-sm text-base-content/50">
            {week_label(@monday)}
            <.link
              :if={@monday != Date.beginning_of_week(today())}
              id="this-week"
              patch={week_path(today(), @step)}
              data-transition={if Date.after?(@monday, today()), do: "previous", else: "next"}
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
          patch={week_path(Date.add(@monday, 7), @step)}
          data-transition="next"
          aria-label={gettext("Next week")}
        >
          <.icon name="hero-chevron-right" class="size-5" />
        </.button>
      </div>

      <.tonight :if={@tonight} dinner={@tonight} />

      <%!-- Only the step a tap would open carries a transition (page_transitions.js): one on
           the open step would wait for a change that never comes. --%>
      <div
        id="step-tabs"
        role="tablist"
        data-step={@step}
        class="step-tabs tabs tabs-box relative grid grid-cols-2"
      >
        <span class="step-pill" aria-hidden="true"></span>
        <button
          id="plan-tab"
          role="tab"
          aria-selected={to_string(@step == :plan)}
          phx-click={go_to_step(@monday, :plan)}
          data-transition={@step != :plan && "step-previous"}
          class={["tab gap-1", @step == :plan && "tab-active"]}
        >
          {gettext("Meals")} <span class="text-xs opacity-60">{@planned}/7</span>
        </button>
        <button
          id="shop-tab"
          role="tab"
          aria-selected={to_string(@step == :shop)}
          phx-click={go_to_step(@monday, :shop)}
          data-transition={@step != :shop && "step-next"}
          class={["tab gap-1", @step == :shop && "tab-active"]}
        >
          {gettext("Groceries")}
          <.icon
            :if={@sent_week && @to_send == 0}
            name="hero-check-circle-mini"
            class="size-4 text-success"
          />
          <span :if={@to_send > 0} class="text-xs opacity-60">{@to_send}</span>
        </button>
      </div>

      <div :if={@step == :plan} id="plan-step" class="step-panel space-y-4 pb-24">
        <div :if={@planned > 0} class="space-y-1">
          <%!-- Not a <progress>: its value can't transition, and this one fills as days are planned. --%>
          <div
            id="week-progress"
            role="progressbar"
            aria-valuenow={@planned}
            aria-valuemin="0"
            aria-valuemax="7"
            aria-label={gettext("%{count} of 7 days planned", count: @planned)}
            class="h-2 w-full overflow-hidden rounded-box bg-base-content/20"
          >
            <div
              class={["week-progress-fill h-full", (@planned == 7 && "bg-success") || "bg-primary"]}
              style={"width: #{@planned / 7 * 100}%"}
            />
          </div>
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
            <.icon name="hero-sparkles-mini" class="sparkle-pop size-4" /> {gettext("Week sorted.")}
          </p>
        </div>

        <ul id="days" class="list rounded-box border border-base-300 bg-base-100">
          <li
            :for={day <- @days}
            id={"day-#{day.date}"}
            class="list-row items-center gap-3 py-2 transition-opacity phx-click-loading:opacity-50"
          >
            <span class={[
              "w-14 shrink-0 whitespace-nowrap text-sm",
              day.date == today() && "text-primary"
            ]}>
              <span class="font-semibold">{weekday(day.date)}</span>
              <span class={day.date != today() && "text-base-content/50"}>
                {day.date.day}
              </span>
            </span>
            <ul class="menu list-col-grow w-full min-w-0 flex-nowrap p-0 text-base">
              <.dinner date={day.date} dinners={day.dinners} />
            </ul>
          </li>
        </ul>

        <.sticky_bar>
          <.button
            id="to-shop"
            variant="primary"
            class="w-full"
            phx-click={go_to_step(@monday, :shop)}
            data-transition="step-next"
          >
            {gettext("Next: groceries")}
            <.icon name="hero-arrow-right-mini" class="size-4" />
          </.button>
        </.sticky_bar>
      </div>

      <div
        :if={@step == :shop}
        id="shop-step"
        class="step-panel space-y-5 pb-24"
      >
        <div>
          <div class="mb-2 flex items-baseline justify-between">
            <p class="text-sm font-medium text-base-content/60">{gettext("What's going in")}</p>
            <.link
              navigate={~p"/list-rules"}
              id="edit-list-rules"
              class="link text-sm text-base-content/60"
            >
              {gettext("Edit list rules")}
            </.link>
          </div>
          <div class="flex flex-wrap gap-2">
            <.chip
              :for={planned <- @on_menu}
              id={"shop-#{planned.id}"}
              on={planned.id not in @skip_planned}
              push={JS.push("toggle_planned", value: %{id: planned.id})}
            >
              {weekday(planned.date)} · {planned.meal.title}
            </.chip>
            <.chip
              :if={@always_add_count > 0}
              id="shop-always-add"
              on={@include_always_add}
              push={JS.push("toggle_always_add")}
            >
              <.icon name="hero-star-mini" class="size-4" />
              {gettext("Always add")} · {@always_add_count}
            </.chip>
          </div>
        </div>

        <div :if={@sent_week} id="sent" role="status" class="alert alert-soft text-sm">
          <.icon name="hero-check-circle" class="size-5 text-success" />
          <span>
            {ngettext("Sent 1 item", "Sent %{count} items", @sent_week.item_count)}
            <.sent_at id="sent-at-note" at={@sent_week.sent_at} />. {gettext(
              "Only new or changed items go out again."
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
          {gettext("Nothing to buy yet. Plan a dinner or choose what to always add.")}
        </p>

        <%!-- Until closed, then gone for good on this device. --%>
        <div
          :if={@shopping != []}
          id="shop-hint"
          phx-hook=".ShopHint"
          phx-update="ignore"
          hidden
          class="alert alert-soft items-start text-sm"
        >
          <.icon name="hero-light-bulb" class="size-5 text-primary" />
          <span>
            {gettext(
              "Untick what you already have. The ⋯ menu moves an item to another shop, or marks it as had at home so it starts unticked every week."
            )}
          </span>
          <button
            type="button"
            class="btn btn-ghost btn-xs btn-circle text-base-content/40"
            aria-label={gettext("close")}
          >
            <.icon name="hero-x-mark-mini" class="size-4" />
          </button>
        </div>
        <script :type={Phoenix.LiveView.ColocatedHook} name=".ShopHint">
          export default {
            mounted() {
              if (localStorage.getItem("phx:shop-hint")) return
              this.el.hidden = false
              this.el.querySelector("button").addEventListener("click", () => {
                localStorage.setItem("phx:shop-hint", "done")
                this.el.hidden = true
              })
            }
          }
        </script>

        <div :for={group <- @shopping} id={"store-#{(group.store && group.store.uuid) || "none"}"}>
          <h3 class="mb-2 text-sm font-medium text-base-content/60">
            {(group.store && group.store.name) || gettext("No Bring! list yet")}
          </h3>
          <ul class="list rounded-box border border-base-300 bg-base-100">
            <%= for {section, items} <- by_section(group.items) do %>
              <li class="px-4 pt-3 pb-1 text-xs font-semibold tracking-wide text-base-content/50 uppercase">
                {section || gettext("Other")}
              </li>
              <li
                :for={{item, i} <- items}
                id={"item-#{item.ingredient.id}"}
                class="group list-row items-center py-1.5"
                style={"--i: #{i}"}
              >
                <%!-- Pops in, down the list, only just after a send. --%>
                <.icon
                  :if={item.sent?}
                  name="hero-check-circle-solid"
                  class={["size-5 text-success", @just_sent && "sent-pop"]}
                />
                <.input
                  :if={!item.sent?}
                  type="checkbox"
                  id={"shop-item-#{item.ingredient.id}"}
                  name="shop_item"
                  checked={ShoppingList.ticked?(item, @toggled)}
                  phx-click="toggle_item"
                  phx-value-ingredient={item.ingredient.id}
                  wrapper_class={nil}
                />
                <label
                  for={"shop-item-#{item.ingredient.id}"}
                  class="list-col-grow flex min-w-0 cursor-pointer items-center gap-2"
                >
                  <span class={[
                    "truncate transition-opacity group-has-[.checkbox:not(:checked)]:opacity-50",
                    item.sent? && "text-base-content/50"
                  ]}>
                    {item.ingredient.name}
                    <span :if={item.details} class="text-sm text-base-content/50">· {item.details}</span>
                  </span>
                  <span :if={item.always_add?} class="badge badge-ghost badge-sm shrink-0">
                    {gettext("always add")}
                  </span>
                  <span :if={item.leave_off?} class="badge badge-ghost badge-sm shrink-0">
                    {gettext("at home")}
                  </span>
                  <%!-- The tick shows it; this names it for screen readers. --%>
                  <span :if={item.sent?} class="sr-only">
                    {gettext("sent")}
                  </span>
                  <%!-- Only what the next send would put on Bring!; an unticked item isn't new. --%>
                  <span
                    :if={@sent_week && item.changed? && ShoppingList.ticked?(item, @toggled)}
                    class="badge badge-primary badge-soft badge-sm shrink-0"
                  >
                    {gettext("new")}
                  </span>
                </label>
                <%!-- Moving a sent item wouldn't move it on Bring! --%>
                <div :if={!item.sent?} class="dropdown dropdown-end">
                  <div
                    tabindex="0"
                    role="button"
                    class="btn btn-ghost btn-sm btn-square text-base-content/40"
                    aria-label={gettext("Options for %{name}", name: item.ingredient.name)}
                  >
                    <.icon name="hero-ellipsis-horizontal-mini" class="size-4" />
                  </div>
                  <ul
                    tabindex="0"
                    class="dropdown-content menu z-30 w-max min-w-48 rounded-box bg-base-100 p-1 shadow-lg pointer-coarse:text-base"
                  >
                    <li class="menu-title">{gettext("Buy at")}</li>
                    <li :for={list <- @lists}>
                      <button
                        id={"move-#{item.ingredient.id}-#{list.uuid}"}
                        phx-click="set_store"
                        phx-value-ingredient={item.ingredient.id}
                        phx-value-store={list.id}
                        aria-pressed={to_string(!!group.store && group.store.uuid == list.uuid)}
                        class="flex justify-between gap-4 whitespace-nowrap"
                      >
                        {list.name}
                        <.icon
                          :if={group.store && group.store.uuid == list.uuid}
                          name="hero-check-mini"
                          class="size-4 text-primary"
                        />
                      </button>
                    </li>
                    <li class="menu-title">{gettext("List rules")}</li>
                    <li>
                      <button
                        id={"leave_off-#{item.ingredient.id}"}
                        phx-click="toggle_leave_off"
                        phx-value-ingredient={item.ingredient.id}
                        aria-pressed={to_string(item.leave_off?)}
                        class="flex gap-2 whitespace-nowrap"
                      >
                        <.icon name="hero-home-mini" class="size-4 opacity-60" />
                        {gettext("Have at home")}
                        <.icon
                          :if={item.leave_off?}
                          name="hero-check-mini"
                          class="ms-auto size-4 text-primary"
                        />
                      </button>
                    </li>
                  </ul>
                </div>
              </li>
            <% end %>
          </ul>
        </div>

        <.sticky_bar :if={@to_send > 0}>
          <.button
            id="send-to-bring"
            variant="primary"
            class="w-full"
            phx-click="send"
          >
            {if @sent_week,
              do: ngettext("Send 1 new item", "Send %{count} new items", @to_send),
              else: ngettext("Send 1 item to Bring!", "Send %{count} items to Bring!", @to_send)}
          </.button>
        </.sticky_bar>
      </div>

      <%!-- A daisyUI modal: a sheet on phones, a dialog on wider screens. It stays in the page
           and JS commands toggle modal-open, so daisyUI animates it both ways and opening
           doesn't wait for the server. --%>
      <div
        id="meal-picker"
        class="modal modal-bottom pb-[var(--keyboard,0px)] sm:modal-middle"
        role="dialog"
        aria-modal="true"
        aria-labelledby="meal-picker-title"
        phx-window-keydown={hide_picker() |> JS.push("close_picker")}
        phx-key="Escape"
      >
        <.focus_wrap
          id="meal-picker-box"
          class="modal-box flex max-h-[min(80vh,calc(100dvh-var(--keyboard,0px)-2rem))] flex-col"
        >
          <%!-- Hidden until the server answers, so a reopened picker never shows the last day. --%>
          <div class="mb-3 min-w-0 phx-click-loading:invisible">
            <h2 id="meal-picker-title" class="min-h-6 font-semibold">
              <span :if={@picking}>{weekday(@picking)} {@picking.day}</span>
            </h2>
          </div>
          <ul class="menu -mx-2 mb-2 w-auto p-0 text-base">
            <li>
              <button
                id="eat-out"
                phx-click={JS.push("eat_out") |> hide_picker()}
                data-fly-to={@picking}
                class="justify-between py-2.5"
              >
                <span class="flex items-center gap-2">
                  <.icon name="hero-building-storefront-mini" class="size-4 opacity-60" />
                  <span data-fly-title>{gettext("No cooking")}</span>
                </span>
                <.icon
                  :if={match?([%{eating_out: true} | _], @on_day)}
                  name="hero-check-mini"
                  class="size-4 text-success"
                />
              </button>
            </li>
          </ul>
          <.form for={%{}} id="meal-search" phx-change="search" phx-submit="search">
            <.input
              type="search"
              name="q"
              value={@query}
              placeholder={gettext("Search meals")}
              autocomplete="off"
              phx-debounce="100"
              class="input w-full"
            />
          </.form>
          <ul
            id="choices"
            phx-update="stream"
            class="menu -mx-2 w-auto flex-nowrap overflow-y-auto text-base"
          >
            <li
              id="choices-empty"
              class="hidden px-2 py-4 text-center text-sm text-base-content/60 only:block"
            >
              {gettext("No meals found.")}
            </li>
            <li :for={{id, meal} <- @streams.choices} id={id}>
              <button
                phx-click={(@toggling && JS.push("choose")) || JS.push("choose") |> hide_picker()}
                phx-value-meal={meal.id}
                data-fly-to={!@toggling && @picking}
                class="justify-between py-2.5"
              >
                <span data-fly-title>{meal.title}</span>
                <.icon
                  :if={Enum.any?(@on_day || [], &(&1.meal_id == meal.id))}
                  name="hero-check-mini"
                  class="size-4 text-success"
                />
              </button>
            </li>
          </ul>
          <button
            :if={!@all && String.trim(@query) == ""}
            id="view-all"
            type="button"
            phx-click="view_all"
            class="btn btn-ghost mt-1 justify-start"
          >
            <.icon name="hero-chevron-down-mini" class="size-4" />
            {gettext("View all meals")}
          </button>
          <.link
            :if={String.trim(@query) != ""}
            id="add-meal"
            navigate={~p"/meals/new?#{[title: String.trim(@query)]}"}
            class="btn btn-ghost mt-1 justify-start"
          >
            <.icon name="hero-plus-mini" class="size-4" />
            {gettext("Add “%{title}” as a new meal", title: String.trim(@query))}
          </.link>
          <.button
            :if={@toggling}
            id="picker-done"
            variant="primary"
            class="mt-3"
            phx-click={hide_picker() |> JS.push("close_picker")}
          >
            {gettext("Done")}
          </.button>
        </.focus_wrap>
        <button
          type="button"
          class="modal-backdrop"
          phx-click={hide_picker() |> JS.push("close_picker")}
        >
          {gettext("Close")}
        </button>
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

  attr :dinner, :any, required: true, doc: "the meals, or :eating_out"

  defp tonight(assigns) do
    ~H"""
    <section id="tonight" class="card bg-primary text-primary-content">
      <div class="card-body gap-3 p-5">
        <p class="text-xs font-medium uppercase tracking-wider opacity-70">{gettext("Tonight")}</p>
        <h2 class="text-2xl font-semibold tracking-tight">
          {if @dinner == :eating_out,
            do: gettext("No cooking"),
            else: Enum.map_join(@dinner, " & ", & &1.title)}
        </h2>
        <div :if={@dinner != :eating_out} class="flex flex-wrap items-center gap-x-1 gap-y-2">
          <.link :for={meal <- @dinner} navigate={~p"/meals/#{meal}"} class="btn btn-sm mr-2">
            <.icon name="hero-clipboard-document-list-mini" class="size-4" />
            {if length(@dinner) == 1, do: gettext("Ingredients"), else: meal.title}
          </.link>
          <a
            :for={link <- Enum.flat_map(@dinner, & &1.links)}
            href={link}
            target="_blank"
            rel="noopener noreferrer"
            class="inline-flex max-w-64 items-center gap-1.5 rounded-field px-2 py-1 text-sm opacity-75 transition hover:bg-primary-content/10 hover:opacity-100"
          >
            <.icon name="hero-arrow-top-right-on-square-mini" class="size-4 shrink-0" />
            <span class="truncate">{String.replace_prefix(URI.parse(link).host, "www.", "")}</span>
          </a>
          <a
            :for={file <- Enum.flat_map(@dinner, & &1.files)}
            href={~p"/files/#{file.id}"}
            target="_blank"
            class="inline-flex max-w-64 items-center gap-1.5 rounded-field px-2 py-1 text-sm opacity-75 transition hover:bg-primary-content/10 hover:opacity-100"
            title={file.filename}
          >
            <.icon name="hero-document-text-mini" class="size-4 shrink-0" />
            <span class="truncate">{Path.rootname(file.filename)}</span>
          </a>
        </div>
      </div>
    </section>
    """
  end

  attr :date, Date, required: true
  attr :dinners, :list, required: true, doc: "the day's planned days, with their meals"

  # A menu item with the day's dinner or "Choose dinner", and a clear button. The menu
  # highlights the whole item, clear button included.
  defp dinner(assigns) do
    ~H"""
    <li class="min-w-0 flex-nowrap">
      <div class="flex min-w-0 items-center gap-1 px-1.5 py-0.5">
        <button
          id={"pick-#{@date}"}
          phx-click={JS.push("pick", loading: "#meal-picker") |> show_picker()}
          phx-value-date={@date}
          class="flex min-w-0 flex-1 items-center gap-2 py-1 text-left"
        >
          <span
            :if={match?([%{eating_out: true} | _], @dinners)}
            class="flex items-center gap-1.5 text-base-content/70"
          >
            <.icon name="hero-building-storefront-mini" class="size-4 shrink-0 opacity-60" />
            <span data-fly-title class="truncate font-medium">{gettext("No cooking")}</span>
          </span>
          <%!-- Not a <ul>: the menu would indent it as a submenu. --%>
          <div
            :if={match?([%{eating_out: false} | _], @dinners)}
            data-fly-title
            class="flex min-w-0 flex-col font-medium"
          >
            <span :for={d <- @dinners} class="truncate">{d.meal.title}</span>
          </div>
          <span :if={@dinners == []} class="flex items-center gap-1.5 text-base-content/40">
            <.icon name="hero-plus-mini" class="size-4" /> {gettext("Add meal(s)")}
          </span>
        </button>
        <button
          :if={@dinners != []}
          id={"clear-#{@date}"}
          phx-click={JS.push("clear", value: %{date: @date}, loading: "#day-#{@date}")}
          class="btn btn-ghost btn-sm btn-circle shrink-0 text-base-content/40 hover:text-error"
          aria-label={gettext("Clear %{day}'s dinner", day: weekday(@date))}
        >
          <.icon name="hero-x-mark-mini" class="size-4" />
        </button>
      </div>
    </li>
    """
  end

  attr :id, :string, required: true
  attr :on, :boolean, required: true
  attr :push, JS, required: true
  attr :rest, :global
  slot :inner_block, required: true

  # Flips at once in the browser, styled from aria-pressed, then tells the server.
  # ponytail: LiveView re-applies the flipped value on every patch, so a household member's
  # change to the same chip, arriving by PubSub, stays hidden here until a reload; key the
  # id on @on (losing keyboard focus) or move to a hook if that bites.
  defp chip(assigns) do
    ~H"""
    <button
      id={@id}
      aria-pressed={to_string(@on)}
      data-flip
      class={[
        "btn btn-sm rounded-full transition",
        "aria-pressed:btn-soft aria-pressed:btn-primary",
        "aria-[pressed=false]:btn-outline aria-[pressed=false]:border-dashed aria-[pressed=false]:border-base-content/25 aria-[pressed=false]:text-base-content/60 aria-[pressed=false]:font-normal"
      ]}
      phx-click={JS.toggle_attribute(@push, {"aria-pressed", "true", "false"})}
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
    <%!-- On phones it rides just above the tab bar, which already clears the home indicator. --%>
    <div class="fixed inset-x-0 bottom-[calc(4rem+env(safe-area-inset-bottom))] z-20 px-4 pb-3 sm:bottom-0 sm:pb-[max(1rem,env(safe-area-inset-bottom))]">
      <div class="mx-auto max-w-2xl drop-shadow-lg">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  # The pill slides at once; the panel follows when the patch lands.
  defp go_to_step(monday, step) do
    JS.set_attribute({"data-step", step}, to: "#step-tabs")
    |> JS.patch(week_path(monday, step))
  end

  @impl true
  # A planned day's picker ticks meals on and off and stays open; an empty day's closes on
  # the first choice.
  def handle_event("pick", %{"date" => date}, socket) do
    date = Date.from_iso8601!(date)

    {:noreply,
     socket
     |> assign(picking: date, toggling: dinners_on(socket.assigns.days, date) != [], all: false)
     |> search("")}
  end

  def handle_event("search", %{"q" => q}, socket), do: {:noreply, search(socket, q)}

  def handle_event("view_all", _params, socket),
    do: {:noreply, socket |> assign(:all, true) |> search(socket.assigns.query)}

  def handle_event("close_picker", _params, socket), do: {:noreply, reset_search(socket)}

  # The picker keeps showing its day while it slides away.
  def handle_event("choose", %{"meal" => meal_id}, socket) do
    %{picking: date, toggling: toggling, days: days, current_scope: scope} = socket.assigns

    case Enum.find(dinners_on(days, date), &(&1.meal_id == meal_id)) do
      nil -> Kitchen.plan_day!(date, meal_id, scope: scope)
      planned -> Kitchen.unplan!(planned, scope: scope)
    end

    socket = load_week(socket)
    # Open still: redraw the ticks, keeping the search.
    if toggling,
      do: {:noreply, search(socket, socket.assigns.query)},
      else: {:noreply, reset_search(socket)}
  end

  def handle_event("eat_out", _params, socket) do
    Kitchen.plan_day!(socket.assigns.picking, nil, %{eating_out: true},
      scope: socket.assigns.current_scope
    )

    {:noreply, socket |> load_week() |> reset_search()}
  end

  def handle_event("clear", %{"date" => date}, socket) do
    for planned <- dinners_on(socket.assigns.days, Date.from_iso8601!(date)),
        do: Kitchen.unplan!(planned, scope: socket.assigns.current_scope)

    {:noreply, load_week(socket)}
  end

  def handle_event("set_store", %{"ingredient" => id, "store" => list_id}, socket) do
    id
    |> Kitchen.get_ingredient!(scope: socket.assigns.current_scope)
    |> Kitchen.set_ingredient_store!(list_id, scope: socket.assigns.current_scope)

    {:noreply, load_week(socket)}
  end

  def handle_event("toggle_planned", %{"id" => id}, socket) do
    {:noreply, socket |> update(:skip_planned, &toggle(&1, id)) |> save_review() |> load_week()}
  end

  def handle_event("toggle_always_add", _params, socket) do
    {:noreply, socket |> update(:include_always_add, &(!&1)) |> save_review() |> load_week()}
  end

  def handle_event("toggle_item", %{"ingredient" => id}, socket) do
    {:noreply, socket |> update(:toggled, &toggle(&1, id)) |> save_review()}
  end

  # Starts the item from its new default (left-off ones unticked), like a fresh visit.
  def handle_event("toggle_leave_off", %{"ingredient" => id}, socket) do
    scope = socket.assigns.current_scope
    ingredient = Kitchen.get_ingredient!(id, scope: scope)
    Kitchen.set_leave_off!(ingredient, !ingredient.leave_off, scope: scope)

    {:noreply, socket |> update(:toggled, &List.delete(&1, id)) |> save_review() |> load_week()}
  end

  def handle_event("send", _params, socket) do
    selection = Map.take(socket.assigns, [:skip_planned, :toggled, :include_always_add])

    socket =
      case Kitchen.send_to_bring(socket.assigns.monday, selection,
             scope: socket.assigns.current_scope
           ) do
        :ok ->
          socket |> assign(send_failed: nil, just_sent: true) |> load_week()

        {:error, error} ->
          assign(socket, :send_failed, %{
            reason: error_message(error),
            text: as_text(socket.assigns.shopping, socket.assigns.toggled)
          })
      end

    {:noreply, socket}
  end

  # A shop's items, already in section order, as `{section_name, [{item, index}]}`; the index
  # runs across sections, for the pop-in stagger.
  defp by_section(items) do
    items
    |> Enum.with_index()
    |> Enum.chunk_by(fn {item, _i} -> item.ingredient.section_name end)
    |> Enum.map(fn [{first, _} | _] = chunk -> {first.ingredient.section_name, chunk} end)
  end

  defp toggle(list, value),
    do: if(value in list, do: List.delete(list, value), else: [value | list])

  defp dinners_on(days, date), do: Enum.find(days, &(&1.date == date)).dinners

  # The next opening starts from every meal. Closing has moved focus back to the day by
  # the time this lands, so LiveView updates the search field, which it won't while focused.
  defp reset_search(%{assigns: %{query: "", all: false}} = socket), do: socket
  defp reset_search(socket), do: socket |> assign(:all, false) |> search("")

  defp show_picker(js) do
    js
    |> JS.push_focus()
    |> JS.add_class("modal-open", to: "#meal-picker")
    |> JS.focus(to: "#meal-search input")
  end

  defp hide_picker(js \\ %JS{}) do
    js
    |> JS.remove_class("modal-open", to: "#meal-picker")
    |> JS.pop_focus()
  end

  # The day's picked meals come first. Unsearched, they're followed by the five most-cooked
  # meals not already on a day this week; a search or "view all" shows every match, picked
  # ones first.
  defp search(socket, q) do
    opts = [scope: socket.assigns.current_scope]
    # Mount searches before the week has loaded.
    {days, picking} = {socket.assigns[:days] || [], socket.assigns[:picking]}
    picked = for day <- days, day.date == picking, d <- day.dinners, d.meal, do: d.meal
    picked_ids = Enum.map(picked, & &1.id)

    meals =
      if String.trim(q) == "" and !socket.assigns[:all] do
        taken = for day <- days, d <- day.dinners, d.meal_id, do: d.meal_id
        page = [limit: 5 + length(taken)]

        suggestions =
          Kitchen.search_meals!(
            q,
            %{
              sort: :times_cooked,
              order: :desc,
              today: DinnerPlans.Accounts.today(socket.assigns.current_scope)
            },
            [page: page] ++ opts
          ).results
          |> Enum.reject(&(&1.id in taken))
          |> Enum.take(5)

        picked ++ suggestions
      else
        Kitchen.search_meals!(q, opts) |> Enum.sort_by(&(&1.id not in picked_ids))
      end

    socket
    |> assign(:query, q)
    |> stream(:choices, meals, reset: true)
  end

  # The list as plain text, to paste into Bring! by hand.
  defp as_text(groups, toggled) do
    groups
    |> Enum.map(fn group ->
      %{group | items: Enum.filter(group.items, &ShoppingList.ticked?(&1, toggled))}
    end)
    |> Enum.reject(&(&1.items == []))
    |> Enum.map_join("\n\n", fn group ->
      lines =
        Enum.map(group.items, fn item ->
          Enum.join(Enum.reject([item.ingredient.name, item.details], &is_nil/1), " – ")
        end)

      Enum.join([(group.store && group.store.name) || "?" | lines], "\n")
    end)
  end

  defp week_path(date, step) do
    week = Date.to_iso8601(Date.beginning_of_week(date))
    if step == :shop, do: ~p"/?week=#{week}&step=groceries", else: ~p"/?week=#{week}"
  end

  defp relative_week(monday) do
    case Date.diff(monday, Date.beginning_of_week(today())) do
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
