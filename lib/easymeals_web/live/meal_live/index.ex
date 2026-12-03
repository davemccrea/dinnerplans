defmodule EasymealsWeb.MealLive.Index do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, gettext("Meals"))
     |> stream(:meals, Kitchen.list_meals!(query: [sort: :title]))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="flex items-center justify-between">
        <h1 class="text-2xl font-semibold tracking-tight">{gettext("Meals")}</h1>
        <.link
          id="new-meal"
          navigate={~p"/meals/new"}
          class="rounded-full bg-base-content px-4 py-2 text-sm font-medium text-base-100 transition hover:opacity-85 active:scale-95"
        >
          {gettext("New meal")}
        </.link>
      </div>

      <ul
        id="meals"
        phx-update="stream"
        class="divide-y divide-base-300 overflow-hidden rounded-2xl border border-base-300"
      >
        <li
          id="meals-empty"
          class="hidden px-4 py-8 text-center text-sm text-base-content/60 only:block"
        >
          {gettext("No meals yet.")}
        </li>
        <li :for={{id, meal} <- @streams.meals} id={id}>
          <.link
            navigate={~p"/meals/#{meal}"}
            class="flex items-center justify-between px-4 py-3 font-medium transition hover:bg-base-200"
          >
            {meal.title}
            <.icon name="hero-chevron-right-mini" class="size-5 text-base-content/40" />
          </.link>
        </li>
      </ul>
    </Layouts.app>
    """
  end
end
