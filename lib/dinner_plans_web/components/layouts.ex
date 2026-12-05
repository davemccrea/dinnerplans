defmodule DinnerPlansWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use DinnerPlansWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://phoenix.hexdocs.pm/scopes.html)"

  attr :active, :atom,
    default: nil,
    doc: "the nav section to mark current: :week, :meals, :list_rules or :settings"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <%!-- Fixed, not sticky, so it stays put while the page rubber-bands under it, and <main> is padded
      by its height (navbar 4rem + border). Its own view-transition name keeps it in place while the page
      under it moves (app.css). --%>
    <header class="fixed inset-x-0 top-0 z-10 [view-transition-name:site-header] border-b border-base-300 bg-base-100 px-4">
      <%!-- Padded like <main>, and the logo pulled back by its own padding, so the word lines up with the page. --%>
      <nav class="navbar mx-auto max-w-2xl gap-1 px-0">
        <.link
          navigate={~p"/"}
          phx-click={select_tab(:week)}
          class="btn btn-ghost -ml-2 mr-auto px-2 text-lg tracking-tight"
        >
          <span aria-hidden="true">🍜</span> DinnerPlans
        </.link>
        <.link
          :for={{key, label, _icon, path} <- nav_items(@current_scope)}
          navigate={path}
          phx-click={select_tab(key)}
          data-tab={key}
          aria-current={@active == key && "page"}
          class="btn btn-ghost btn-sm hidden px-3 sm:inline-flex aria-[current=page]:btn-active"
        >
          {label}
        </.link>
        <.link
          :if={@current_scope}
          id="header-avatar"
          navigate={~p"/settings"}
          phx-click={select_tab(:settings)}
          aria-label={gettext("Settings")}
          class="ml-1 rounded-full transition-opacity hover:opacity-80"
        >
          <.avatar account={@current_scope} />
        </.link>
      </nav>
    </header>

    <main class="px-4 pt-[calc(4rem+1px+1.5rem)] pb-[calc(7rem+env(safe-area-inset-bottom))] sm:pb-12">
      <div class="mx-auto max-w-2xl space-y-6">
        <.install_hint :if={@current_scope} />
        {render_slot(@inner_block)}
      </div>
    </main>

    <%!-- Phones get a tab bar within thumb reach, as native apps do; wider screens keep the header links.
      Its view-transition name keeps it in place while pages move (app.css). --%>
    <nav
      :if={@current_scope}
      class="dock z-10 [view-transition-name:tab-bar] border-t border-base-300 bg-base-100 sm:hidden"
    >
      <.link
        :for={{key, label, icon, path} <- nav_items(@current_scope)}
        navigate={path}
        phx-click={select_tab(key)}
        data-tab={key}
        aria-current={@active == key && "page"}
        class="group transition-colors text-base-content/60 aria-[current=page]:text-primary"
      >
        <.icon name={elem(icon, 0)} class="size-6 group-aria-[current=page]:hidden" />
        <.icon name={elem(icon, 1)} class="size-6 hidden group-aria-[current=page]:block" />
        <span class="dock-label font-medium">{label}</span>
      </.link>
    </nav>

    <.flash_group flash={@flash} />
    """
  end

  # Suggests installing the app, once: on phones only, never inside the installed app, and gone
  # for good on this device once closed or used. Hidden until the hook decides it applies; it
  # shows whichever way of installing fits this browser.
  defp install_hint(assigns) do
    ~H"""
    <div
      id="install-hint"
      phx-hook=".InstallHint"
      phx-update="ignore"
      hidden
      class="alert items-start rounded-box border-base-300 bg-base-100 shadow-sm"
    >
      <.icon name="hero-device-phone-mobile" class="size-5 text-primary" />
      <div class="min-w-0">
        <p class="font-semibold">{gettext("Put DinnerPlans on your home screen")}</p>
        <p data-way="prompt" hidden class="text-sm text-base-content/70">
          {gettext("It opens full screen, like any other app.")}
        </p>
        <p data-way="ios" hidden class="text-sm text-base-content/70">
          {gettext("Tap Share, then Add to Home Screen.")}
        </p>
        <p data-way="menu" hidden class="text-sm text-base-content/70">
          {gettext("Open the browser's menu, then Install app.")}
        </p>
      </div>
      <div class="flex shrink-0 items-center gap-1">
        <button
          type="button"
          data-way="prompt"
          data-action="install"
          hidden
          class="btn btn-primary btn-sm"
        >
          {gettext("Install")}
        </button>
        <button
          type="button"
          data-action="dismiss"
          class="btn btn-ghost btn-sm btn-circle text-base-content/40"
          aria-label={gettext("close")}
        >
          <.icon name="hero-x-mark-mini" class="size-4" />
        </button>
      </div>
    </div>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".InstallHint">
      // window.installPrompt is Chrome's install dialog, kept by app.js when the browser offers one.
      export default {
        mounted() {
          const installed = matchMedia("(display-mode: standalone)").matches || navigator.standalone
          const phone = matchMedia("(pointer: coarse)").matches
          if (installed || !phone || localStorage.getItem("phx:install-hint")) return

          // iPadOS reports itself as a Mac, but a Mac has no touch screen.
          const ios = /iPhone|iPad|iPod/.test(navigator.userAgent) || (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1)
          this.show(window.installPrompt ? "prompt" : ios ? "ios" : "menu")
          this.onInstallable = () => this.show("prompt")
          window.addEventListener("app:installable", this.onInstallable)

          this.el.addEventListener("click", async (e) => {
            const action = e.target.closest("[data-action]")?.dataset.action
            if (action === "dismiss") this.done()
            if (action === "install" && window.installPrompt) {
              window.installPrompt.prompt()
              const {outcome} = await window.installPrompt.userChoice
              window.installPrompt = null
              outcome === "accepted" ? this.done() : this.show(ios ? "ios" : "menu")
            }
          })
        },
        destroyed() { window.removeEventListener("app:installable", this.onInstallable) },
        show(way) {
          for (const el of this.el.querySelectorAll("[data-way]")) el.hidden = el.dataset.way !== way
          this.el.hidden = false
        },
        done() {
          localStorage.setItem("phx:install-hint", "done")
          this.el.hidden = true
        },
      }
    </script>
    """
  end

  # Marks the tapped section current at once, in the header and the tab bar, while the
  # page loads; the new page renders the same, and drops this when it replaces the old.
  defp select_tab(key) do
    JS.remove_attribute("aria-current", to: "[data-tab]")
    |> JS.set_attribute({"aria-current", "page"}, to: "[data-tab=#{key}]")
  end

  defp nav_items(nil), do: []

  # Outline and filled icons spelled out in full, so Tailwind finds both classes.
  defp nav_items(_scope) do
    [
      {:week, gettext("Plan"), {"hero-calendar-days", "hero-calendar-days-solid"}, ~p"/"},
      {:meals, gettext("Meals"), {"hero-book-open", "hero-book-open-solid"}, ~p"/meals"},
      {:list_rules, gettext("List rules"), {"hero-archive-box", "hero-archive-box-solid"},
       ~p"/list-rules"},
      {:settings, gettext("Settings"), {"hero-cog-6-tooth", "hero-cog-6-tooth-solid"},
       ~p"/settings"}
    ]
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <%!-- Bottom corner, stacked in one container, clear of the header (and the phone tab bar, app.css). --%>
    <div
      id={@id}
      aria-live="polite"
      class="toast z-50 bottom-[calc(1rem+env(safe-area-inset-bottom))] max-sm:inset-x-4 max-sm:w-auto sm:end-6 sm:bottom-6"
    >
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end
end
