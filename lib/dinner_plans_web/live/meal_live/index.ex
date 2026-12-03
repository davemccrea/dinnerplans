defmodule DinnerPlansWeb.MealLive.Index do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, gettext("Meals"))
     |> stream(
       :meals,
       Kitchen.list_meals!(
         query: [sort: :title],
         load: [:times_cooked, :last_cooked_on],
         scope: socket.assigns.current_scope
       )
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:meals}>
      <div class="flex items-center justify-between">
        <h1 class="text-2xl font-semibold tracking-tight">{gettext("Meals")}</h1>
        <.button id="new-meal" variant="primary" navigate={~p"/meals/new"}>
          {gettext("New meal")}
        </.button>
      </div>

      <ul
        id="meals"
        phx-update="stream"
        class="menu w-full rounded-box border border-base-300"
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
            class="justify-between py-3 font-medium"
          >
            <span class="flex flex-col">
              {meal.title}
              <.cooked meal={meal} />
            </span>
            <.icon name="hero-chevron-right-mini" class="size-5 text-base-content/40" />
          </.link>
        </li>
      </ul>
    </Layouts.app>
    """
  end
end
