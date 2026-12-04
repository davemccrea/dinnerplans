defmodule DinnerPlansWeb.ChangelogLive do
  use DinnerPlansWeb, :live_view

  @changelog Path.expand("../../../CHANGELOG.md", __DIR__)
  @external_resource @changelog

  # The changelog only uses release headings, bold section titles, bullets and
  # plain lines, so these few rules read it without a Markdown library.
  @releases @changelog
            |> File.read!()
            |> String.split("\n## ", trim: true)
            |> Enum.drop(1)
            |> Enum.map(fn release ->
              [title | lines] = String.split(release, "\n", trim: true)

              {title,
               Enum.map(lines, fn
                 "- " <> item -> {:item, item}
                 "**" <> section -> {:section, String.trim_trailing(section, "**")}
                 text -> {:text, text}
               end)}
            end)

  @impl true
  def mount(_params, _session, socket), do: {:ok, assign(socket, releases: @releases)}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:settings}>
      <.link navigate={~p"/settings"} class="btn btn-ghost btn-sm -ml-3">
        <.icon name="hero-arrow-left-mini" class="size-4" /> {gettext("Settings")}
      </.link>
      <h1 class="text-2xl font-semibold tracking-tight">{gettext("What's new")}</h1>

      <div class="divide-y divide-base-300 *:py-6 *:last:pb-0">
        <section :for={{title, lines} <- @releases} class="space-y-2">
          <h2 class="text-lg font-semibold tracking-tight">{title}</h2>
          <%= for line <- lines do %>
            <h3 :if={elem(line, 0) == :section} class="pt-2 text-sm font-semibold">
              {elem(line, 1)}
            </h3>
            <p :if={elem(line, 0) == :item} class="flex gap-2 text-sm text-base-content/80">
              <span class="text-base-content/40">•</span>{elem(line, 1)}
            </p>
            <p :if={elem(line, 0) == :text} class="text-sm text-base-content/60">{elem(line, 1)}</p>
          <% end %>
        </section>
      </div>
    </Layouts.app>
    """
  end
end
