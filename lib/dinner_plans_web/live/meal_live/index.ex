defmodule DinnerPlansWeb.MealLive.Index do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen

  @per_page 20

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)
    {:ok, assign(socket, :page_title, gettext("Meals"))}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    q = params["q"] || ""

    page =
      case Integer.parse(params["page"] || "") do
        {n, ""} when n > 0 -> n
        _ -> 1
      end

    {:noreply, load(socket, q, page)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket),
    do: {:noreply, load(socket, socket.assigns.query, socket.assigns.page)}

  defp load(socket, q, page) do
    meals =
      Kitchen.search_meals!(q,
        page: [limit: @per_page, offset: (page - 1) * @per_page, count: true],
        load: [:times_cooked, :last_cooked_on],
        scope: socket.assigns.current_scope
      )

    socket
    |> assign(query: q, page: page, pages: max(ceil(meals.count / @per_page), 1))
    |> stream(:meals, meals.results, reset: true)
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    {:noreply, push_patch(socket, to: meals_path(q, 1), replace: true)}
  end

  defp meals_path(q, page) do
    ~p"/meals?#{Enum.reject([q: q, page: page], fn {_, v} -> v in ["", 1] end)}"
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

      <.form for={%{}} id="meal-search" phx-change="search" phx-submit="search">
        <.input
          type="search"
          name="q"
          value={@query}
          placeholder={gettext("Search meals or ingredients")}
          autocomplete="off"
          phx-debounce="200"
          class="input w-full"
        />
      </.form>

      <ul
        id="meals"
        phx-update="stream"
        class="menu w-full rounded-box border border-base-300 text-base"
      >
        <li
          id="meals-empty"
          class="hidden px-4 py-8 text-center text-sm text-base-content/60 only:block"
        >
          {if @query == "", do: gettext("No meals yet."), else: gettext("No meals found.")}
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

      <nav :if={@pages > 1} id="meal-pages" class="join mx-auto flex w-fit">
        <.link
          patch={meals_path(@query, @page - 1)}
          class={["join-item btn", @page == 1 && "btn-disabled"]}
          aria-label={gettext("Previous page")}
        >
          <.icon name="hero-chevron-left-mini" class="size-5" />
        </.link>
        <span class="join-item btn pointer-events-none">
          {gettext("Page %{page} of %{pages}", page: @page, pages: @pages)}
        </span>
        <.link
          patch={meals_path(@query, @page + 1)}
          class={["join-item btn", @page == @pages && "btn-disabled"]}
          aria-label={gettext("Next page")}
        >
          <.icon name="hero-chevron-right-mini" class="size-5" />
        </.link>
      </nav>
    </Layouts.app>
    """
  end
end
