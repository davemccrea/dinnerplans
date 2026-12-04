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
    doc: "the nav section to mark current: :week, :meals, :staples or :settings"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <%!-- Its own view-transition name keeps it in place while the page under it moves (app.css). --%>
    <header class="sticky top-0 z-10 [view-transition-name:site-header] border-b border-base-300 bg-base-100/90 backdrop-blur">
      <nav class="navbar mx-auto max-w-2xl gap-1">
        <.link navigate={~p"/"} class="btn btn-ghost mr-auto px-2 text-lg tracking-tight">
          DinnerPlans
        </.link>
        <.link
          :for={{key, label, _icon, path} <- nav_items(@current_scope)}
          navigate={path}
          aria-current={@active == key && "page"}
          class={["btn btn-ghost btn-sm hidden px-3 sm:inline-flex", @active == key && "btn-active"]}
        >
          {label}
        </.link>
        <.link
          :if={@current_scope}
          id="header-avatar"
          navigate={~p"/settings"}
          aria-label={gettext("Settings")}
          class="ml-1 rounded-full transition-opacity hover:opacity-80"
        >
          <.avatar account={@current_scope} />
        </.link>
      </nav>
    </header>

    <main class="px-4 pt-6 pb-[calc(5.5rem+env(safe-area-inset-bottom))] sm:pb-6">
      <div class="mx-auto max-w-2xl space-y-6">
        {render_slot(@inner_block)}
      </div>
    </main>

    <%!-- Phones get a tab bar within thumb reach, as native apps do; wider screens keep the header links.
      Its view-transition name keeps it in place while pages move (app.css). --%>
    <nav
      :if={@current_scope}
      class="dock z-10 [view-transition-name:tab-bar] border-t border-base-300 bg-base-100/90 backdrop-blur sm:hidden"
    >
      <.link
        :for={{key, label, icon, path} <- nav_items(@current_scope)}
        navigate={path}
        aria-current={@active == key && "page"}
        class={["transition-colors", (@active == key && "text-primary") || "text-base-content/60"]}
      >
        <.icon name={elem(icon, if(@active == key, do: 1, else: 0))} class="size-6" />
        <span class="dock-label font-medium">{label}</span>
      </.link>
    </nav>

    <.flash_group flash={@flash} />
    """
  end

  defp nav_items(nil), do: []

  # Outline and filled icons spelled out in full, so Tailwind finds both classes.
  defp nav_items(_scope) do
    [
      {:week, gettext("Plan"), {"hero-calendar-days", "hero-calendar-days-solid"}, ~p"/"},
      {:meals, gettext("Meals"), {"hero-book-open", "hero-book-open-solid"}, ~p"/meals"},
      {:staples, gettext("Staples"), {"hero-archive-box", "hero-archive-box-solid"},
       ~p"/staples"},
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
