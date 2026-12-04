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
      <nav class="navbar mx-auto max-w-2xl gap-0.5 sm:gap-1">
        <%!-- The name gives way on the narrowest phones so the tabs never push the page sideways. --%>
        <.link
          navigate={~p"/"}
          class="btn btn-ghost mr-auto min-w-0 shrink px-2 text-base tracking-tight sm:text-lg"
        >
          <span class="truncate">DinnerPlans</span>
        </.link>
        <.link
          :for={{key, label, path} <- (@current_scope && nav_items()) || []}
          navigate={path}
          aria-current={@active == key && "page"}
          class={["btn btn-ghost btn-sm px-2 sm:px-3", @active == key && "btn-active"]}
        >
          {label}
        </.link>
      </nav>
    </header>

    <main class="px-4 py-6">
      <div class="mx-auto max-w-2xl space-y-6">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  defp nav_items do
    [
      {:week, gettext("Plan"), ~p"/"},
      {:meals, gettext("Meals"), ~p"/meals"},
      {:staples, gettext("Staples"), ~p"/staples"},
      {:settings, gettext("Settings"), ~p"/settings"}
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
    <div id={@id} aria-live="polite">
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
