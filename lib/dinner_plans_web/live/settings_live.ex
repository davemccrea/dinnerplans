defmodule DinnerPlansWeb.SettingsLive do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.SentWeek

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket |> assign(:page_title, gettext("Settings")) |> load_lists()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:settings}>
      <h1 class="text-2xl font-semibold tracking-tight">{gettext("Settings")}</h1>

      <section class="space-y-4">
        <h2 class="text-lg font-semibold tracking-tight">{gettext("Appearance")}</h2>
        <%!-- The theme lives in the browser (localStorage), so the hook marks the current one. --%>
        <div
          id="theme-picker"
          phx-hook=".ThemePicker"
          phx-update="ignore"
          role="group"
          aria-label={gettext("Theme")}
          class="join w-full"
        >
          <button
            :for={
              {theme, label, icon} <- [
                {"system", gettext("System"), "hero-computer-desktop-micro"},
                {"caramellatte", gettext("Light"), "hero-sun-micro"},
                {"coffee", gettext("Dark"), "hero-moon-micro"}
              ]
            }
            id={"theme-#{theme}"}
            type="button"
            data-phx-theme={theme}
            phx-click={JS.dispatch("phx:set-theme")}
            class="btn join-item flex-1"
          >
            <.icon name={icon} class="size-4" /> {label}
          </button>
        </div>
        <script :type={Phoenix.LiveView.ColocatedHook} name=".ThemePicker">
          export default {
            mounted() {
              this.mark()
              // The root layout's script switches the theme on the same click; mark after it.
              this.el.addEventListener("click", () => setTimeout(() => this.mark()))
            },
            mark() {
              const current = localStorage.getItem("phx:theme") || "system"
              for (const button of this.el.querySelectorAll("[data-phx-theme]")) {
                const on = button.dataset.phxTheme === current
                button.classList.toggle("btn-primary", on)
                button.setAttribute("aria-pressed", on)
              }
            }
          }
        </script>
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

      <section class="space-y-4">
        <div class="flex items-center justify-between gap-4">
          <h2 class="text-lg font-semibold tracking-tight">{gettext("Bring! lists")}</h2>
          <.button
            id="sync-now"
            variant="primary"
            class="shrink-0"
            phx-click="sync"
            phx-disable-with={gettext("Syncing…")}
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
          class="list rounded-box border border-base-300"
        >
          <label
            :for={list <- @lists}
            id={"list-#{list.uuid}"}
            class="list-row cursor-pointer items-center hover:bg-base-200"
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
        <h2 class="text-lg font-semibold tracking-tight">{gettext("Account")}</h2>
        <div class="flex items-center justify-between gap-4 rounded-box border border-base-300 px-4 py-3">
          <p class="min-w-0 truncate text-sm">
            <span class="text-base-content/60">{gettext("Signed in as")}</span>
            <span id="signed-in-email" class="font-medium">{@current_scope.email}</span>
          </p>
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
    </Layouts.app>
    """
  end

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

    # Catalogs synced before Swedish was offered lack its names; until a sync they show in English.
    _ = Kitchen.sync_bring(scope: account)
    # A full reload re-renders every page, layout and <html lang> in the new language.
    {:noreply, redirect(socket, to: ~p"/settings")}
  end

  def handle_event("forget_sent", _params, socket) do
    Ash.bulk_destroy!(SentWeek, :destroy, %{}, scope: socket.assigns.current_scope)
    {:noreply, put_flash(socket, :info, gettext("Forgot what was sent"))}
  end

  def handle_event("make_default", %{"uuid" => uuid}, socket) do
    uuid
    |> Kitchen.get_bring_list!(scope: socket.assigns.current_scope)
    |> Kitchen.make_default_list!(scope: socket.assigns.current_scope)

    {:noreply, load_lists(socket)}
  end

  defp load_lists(socket) do
    assign(
      socket,
      :lists,
      Kitchen.list_bring_lists!(query: [sort: :name], scope: socket.assigns.current_scope)
    )
  end
end
