defmodule DinnerPlansWeb.SettingsLive do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Accounts
  alias DinnerPlans.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign_household(Accounts.get_household!(socket.assigns.current_scope.household_id))
     |> load_lists()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:settings}>
      <h1 class="text-2xl font-semibold tracking-tight">{gettext("Settings")}</h1>

      <%!-- Dividers and room between sections so each setting reads as its own group. --%>
      <div class="divide-y divide-base-300 *:py-8 *:first:pt-2 *:last:pb-0">
        <section id="servings" class="flex items-center justify-between gap-4">
          <div>
            <h2 class="text-lg font-semibold tracking-tight">{gettext("Household size")}</h2>
            <p class="text-sm text-base-content/60">
              {gettext("Suggested ingredients are for this many people.")}
            </p>
          </div>
          <div class="join shrink-0" role="group" aria-label={gettext("Household size")}>
            <.button
              id="servings-down"
              class="join-item btn-square"
              phx-click="set_servings"
              phx-value-servings={@household.servings - 1}
              disabled={@household.servings <= 1}
              aria-label={gettext("Fewer people")}
            >
              <.icon name="hero-minus-mini" class="size-4" />
            </.button>
            <span
              id="servings-count"
              class="join-item flex w-12 items-center justify-center border-y border-base-300 font-semibold tabular-nums"
              aria-live="polite"
            >
              {@household.servings}
            </span>
            <.button
              id="servings-up"
              class="join-item btn-square"
              phx-click="set_servings"
              phx-value-servings={@household.servings + 1}
              disabled={@household.servings >= 12}
              aria-label={gettext("More people")}
            >
              <.icon name="hero-plus-mini" class="size-4" />
            </.button>
          </div>
        </section>

        <section class="space-y-4">
          <div class="flex items-center justify-between gap-4">
            <h2 class="text-lg font-semibold tracking-tight">{gettext("Bring! lists")}</h2>
            <.button
              id="sync-now"
              variant="primary"
              class="shrink-0"
              phx-click="sync"
            >
              {gettext("Sync now")}
            </.button>
          </div>
          <p class="text-sm text-base-content/60">
            {gettext("Each Bring! list is a shop. New ingredients go to the default list.")}
          </p>

          <.form
            for={%{}}
            id="default-list-form"
            phx-change="make_default"
            class="list rounded-box border border-base-300 bg-base-100"
          >
            <label
              :for={list <- @lists}
              id={"list-#{list.uuid}"}
              class="list-row cursor-pointer items-center hover:bg-base-300"
            >
              <span class="list-col-grow font-medium">{list.name}</span>
              <span class="flex items-center gap-2 text-sm text-base-content/60">
                <span :if={list.default} class="badge badge-ghost">{gettext("Default")}</span>
                <.input
                  type="radio"
                  id={"list-#{list.uuid}-radio"}
                  name="uuid"
                  value={list.uuid}
                  checked={list.default}
                  wrapper_class="flex"
                  class="radio radio-primary"
                />
              </span>
            </label>
            <p
              :if={@lists == []}
              id="no-lists"
              class="px-4 py-6 text-center text-sm text-base-content/60"
            >
              {gettext("No Bring! lists yet. Press Sync now.")}
            </p>
          </.form>
        </section>

        <section class="space-y-4">
          <div class="flex items-center justify-between gap-4">
            <h2 class="text-lg font-semibold tracking-tight">{gettext("Sent lists")}</h2>
            <.button
              id="forget-sent"
              class="shrink-0"
              phx-click="forget_sent"
              data-confirm={gettext("Send every week's whole list again next time?")}
            >
              {gettext("Forget what was sent")}
            </.button>
          </div>
          <p class="text-sm text-base-content/60">
            {gettext(
              "Once a week is sent, only new or changed items go out again. Forget it to send the whole list again."
            )}
          </p>
        </section>

        <section class="space-y-4">
          <h2 class="text-lg font-semibold tracking-tight">{gettext("Share planning")}</h2>
          <p class="text-sm text-base-content/60">
            {gettext(
              "Send this link to someone you shop with. They sign in with their own Bring! account and plan with you: same meals, week and list rules. The link works once."
            )}
          </p>
          <div class="flex flex-wrap gap-2">
            <%= if @invite_url do %>
              <.button
                id="invite-copy"
                variant="primary"
                phx-hook=".CopyLink"
                data-url={@invite_url}
                data-copied={gettext("Copied")}
              >
                <.icon name="hero-clipboard-document-mini" class="size-4" />
                <span>{gettext("Copy invite link")}</span>
              </.button>
              <.button id="invite-new" variant="ghost" phx-click="new_invite">
                {gettext("Make a new link")}
              </.button>
            <% else %>
              <.button id="invite-new" variant="primary" phx-click="new_invite">
                <.icon name="hero-user-plus-mini" class="size-4" /> {gettext("Make invite link")}
              </.button>
            <% end %>
          </div>
        </section>

        <section class="space-y-4">
          <h2 class="text-lg font-semibold tracking-tight">{gettext("Calendar")}</h2>
          <p class="text-sm text-base-content/60">
            {gettext(
              "Subscribe to see the dinners from a week ago to a week ahead in your calendar app. Anyone with the link can see them."
            )}
          </p>
          <div class="flex flex-wrap gap-2">
            <.button
              id="calendar-subscribe"
              variant="primary"
              href={{:webcal, String.replace(@calendar_url, ~r/\Ahttps?:/, "")}}
            >
              <.icon name="hero-calendar-days-mini" class="size-4" /> {gettext("Subscribe")}
            </.button>
            <.button
              id="calendar-copy"
              phx-hook=".CopyLink"
              data-url={@calendar_url}
              data-copied={gettext("Copied")}
            >
              <.icon name="hero-clipboard-document-mini" class="size-4" />
              <span>{gettext("Copy link")}</span>
            </.button>
            <script :type={Phoenix.LiveView.ColocatedHook} name=".CopyLink">
              export default {
                mounted() {
                  this.el.addEventListener("click", async () => {
                    await navigator.clipboard.writeText(this.el.dataset.url)
                    const label = this.el.querySelector("span")
                    const text = label.textContent
                    label.textContent = this.el.dataset.copied
                    setTimeout(() => (label.textContent = text), 1500)
                  })
                }
              }
            </script>
            <.button
              id="calendar-reset"
              variant="ghost"
              phx-click="reset_calendar"
              data-confirm={gettext("Make a new link? Calendars using the old one stop updating.")}
            >
              {gettext("Reset link")}
            </.button>
          </div>
        </section>

        <section class="space-y-4">
          <h2 class="text-lg font-semibold tracking-tight">{gettext("Language")}</h2>
          <p class="text-sm text-base-content/60">
            {gettext("The app and the Bring! ingredient names use this language.")}
          </p>
          <div id="language-picker" role="group" aria-label={gettext("Language")} class="join w-full">
            <%!-- Each label is in its own language, so it reads right whichever is chosen. --%>
            <button
              :for={{locale, label} <- [{"en-GB", "English"}, {"sv-SE", "Svenska"}]}
              id={"language-#{locale}"}
              type="button"
              phx-click="set_locale"
              phx-value-locale={locale}
              aria-pressed={to_string(@current_scope.locale == locale)}
              class={["btn join-item flex-1", @current_scope.locale == locale && "btn-primary"]}
            >
              {label}
            </button>
          </div>
        </section>

        <section class="flex items-center justify-between gap-4">
          <div>
            <h2 class="text-lg font-semibold tracking-tight">{gettext("Time zone")}</h2>
            <p class="text-sm text-base-content/60">{gettext("Decides which day is today.")}</p>
          </div>
          <.form for={%{}} id="time-zone-form" phx-change="set_time_zone" class="min-w-0">
            <.input
              type="select"
              id="time-zone"
              name="time_zone"
              value={@current_scope.time_zone}
              options={Accounts.Account.time_zones()}
              aria-label={gettext("Time zone")}
              wrapper_class={nil}
              class="select w-56 max-w-full"
            />
          </.form>
        </section>

        <section class="flex items-center justify-between gap-4">
          <h2 class="text-lg font-semibold tracking-tight">{gettext("Appearance")}</h2>
          <%!-- The browser applies the theme at once; the account keeps it for other devices.
            The hook shows the current one, so LiveView leaves the choice alone. --%>
          <div id="theme-picker-field" phx-update="ignore" class="min-w-0">
            <.input
              type="select"
              id="theme-picker"
              name="theme"
              value={nil}
              options={themes()}
              phx-hook=".ThemePicker"
              aria-label={gettext("Theme")}
              class="select w-44 max-w-full"
            />
          </div>
          <script :type={Phoenix.LiveView.ColocatedHook} name=".ThemePicker">
            export default {
              mounted() {
                // The root layout keeps a picked theme here; none means it follows the phone.
                this.el.value = localStorage.getItem("phx:theme") || ""
                // The root layout's script applies and saves the theme.
                this.el.addEventListener("change", () => {
                  this.el.dispatchEvent(new CustomEvent("phx:set-theme", {bubbles: true}))
                  this.pushEvent("set_theme", {theme: this.el.value})
                })
              }
            }
          </script>
        </section>

        <section class="space-y-4">
          <h2 class="text-lg font-semibold tracking-tight">{gettext("Account")}</h2>
          <div class="flex items-center justify-between gap-4 rounded-box border border-base-300 bg-base-100 px-4 py-3">
            <div class="flex min-w-0 items-center gap-3">
              <.avatar account={@current_scope} class="size-10 text-sm" />
              <p class="min-w-0 truncate text-sm">
                <span class="text-base-content/60">{gettext("Signed in as")}</span>
                <span id="signed-in-email" class="font-medium">{@current_scope.email}</span>
              </p>
            </div>
            <.button
              id="sign-out"
              href={~p"/sign-out"}
              method="delete"
              variant="ghost"
              class="btn-sm shrink-0"
            >
              <.icon name="hero-arrow-right-start-on-rectangle-mini" class="size-4" />
              {gettext("Sign out")}
            </.button>
          </div>
        </section>

        <p id="app-version" class="text-center text-xs text-base-content/40">
          v{Application.spec(:dinner_plans, :vsn)} ·
          <.link navigate={~p"/changelog"} class="link link-hover">{gettext("What's new")}</.link>
        </p>
      </div>
    </Layouts.app>
    """
  end

  defp themes,
    do: [
      {gettext("System"), ""} | Enum.map(Accounts.Account.themes(), &{String.capitalize(&1), &1})
    ]

  @impl true
  def handle_event("sync", _params, socket) do
    socket =
      case Kitchen.sync_bring(scope: socket.assigns.current_scope) do
        :ok ->
          put_flash(socket, :info, gettext("Synced with Bring!"))

        {:error, error} ->
          put_flash(
            socket,
            :error,
            gettext("Sync failed: %{error}", error: error_message(error))
          )
      end

    {:noreply, load_lists(socket)}
  end

  def handle_event("set_locale", %{"locale" => locale}, socket) do
    account = DinnerPlans.Accounts.set_account_locale!(socket.assigns.current_scope, locale)

    # Syncs fill in Swedish names on older catalogs and turn custom ingredients named like
    # catalog items into those items, so their names follow the language too.
    _ = Kitchen.sync_bring(scope: account)
    # A full reload re-renders every page, layout and <html lang> in the new language.
    {:noreply, redirect(socket, to: ~p"/settings")}
  end

  def handle_event("set_theme", %{"theme" => theme}, socket) do
    account = Accounts.set_account_theme!(socket.assigns.current_scope, theme)
    {:noreply, assign(socket, :current_scope, account)}
  end

  def handle_event("set_time_zone", %{"time_zone" => time_zone}, socket) do
    account = Accounts.set_account_time_zone!(socket.assigns.current_scope, time_zone)
    Process.put(:time_zone, account.time_zone)
    {:noreply, assign(socket, :current_scope, account)}
  end

  def handle_event("reset_calendar", _params, socket) do
    {:noreply,
     socket
     |> assign_household(Accounts.reset_calendar_token!(socket.assigns.household))
     |> put_flash(:info, gettext("Made a new calendar link"))}
  end

  def handle_event("set_servings", %{"servings" => servings}, socket) do
    case Accounts.set_servings(socket.assigns.household, String.to_integer(servings)) do
      {:ok, household} -> {:noreply, assign_household(socket, household)}
      # Past 1 or 12: the stepper's buttons are disabled there, so nothing to say.
      {:error, _} -> {:noreply, socket}
    end
  end

  def handle_event("new_invite", _params, socket) do
    {:noreply, assign_household(socket, Accounts.new_invite!(socket.assigns.household))}
  end

  def handle_event("forget_sent", _params, socket) do
    Kitchen.forget_sent_weeks!(scope: socket.assigns.current_scope)
    {:noreply, put_flash(socket, :info, gettext("Forgot what was sent"))}
  end

  def handle_event("make_default", %{"uuid" => uuid}, socket) do
    uuid
    |> Kitchen.get_bring_list!(scope: socket.assigns.current_scope)
    |> Kitchen.make_default_list!(scope: socket.assigns.current_scope)

    {:noreply, load_lists(socket)}
  end

  defp assign_household(socket, household) do
    socket
    |> assign(:household, household)
    |> assign(:calendar_url, url(~p"/calendar/#{"#{household.calendar_token}.ics"}"))
    |> assign(:invite_url, household.invite_token && url(~p"/join/#{household.invite_token}"))
  end

  defp load_lists(socket) do
    assign(
      socket,
      :lists,
      Kitchen.list_bring_lists!(query: [sort: :name], scope: socket.assigns.current_scope)
    )
  end
end
