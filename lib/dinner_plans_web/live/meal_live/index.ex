defmodule DinnerPlansWeb.MealLive.Index do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen

  @per_page 20

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)
    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    q = params["q"] || ""
    sort = if params["sort"] in Enum.map(sorts(), &elem(&1, 1)), do: params["sort"], else: "title"

    page =
      case Integer.parse(params["page"] || "") do
        {n, ""} when n > 0 -> n
        _ -> 1
      end

    {:noreply, socket |> assign(:sort, sort) |> load(q, page)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket),
    do: {:noreply, load(socket, socket.assigns.query, socket.assigns.page)}

  defp load(socket, q, page) do
    meals =
      Kitchen.search_meals!(q, %{sort: socket.assigns.sort},
        page: [limit: @per_page, offset: (page - 1) * @per_page, count: true],
        load: [:last_cooked_on, :ingredient_count],
        scope: socket.assigns.current_scope
      )

    socket
    |> assign(query: q, page: page, pages: max(ceil(meals.count / @per_page), 1))
    |> stream(:meals, meals.results, reset: true)
  end

  @impl true
  def handle_event("search", %{"q" => q} = params, socket) do
    sort = params["sort"] || socket.assigns.sort
    {:noreply, push_patch(socket, to: meals_path(q, sort, 1), replace: true)}
  end

  defp meals_path(q, sort, page) do
    params = Enum.reject([q: q, sort: sort, page: page], fn {_, v} -> v in ["", "title", 1] end)
    ~p"/meals?#{params}"
  end

  defp sorted_value(%{kcal: kcal}, "fewest_kcal") when kcal != nil,
    do: "≈ " <> gettext("%{n} kcal", n: kcal)

  defp sorted_value(%{protein_g: g}, "most_protein") when g != nil,
    do: "≈ " <> gettext("%{n} g protein", n: g)

  defp sorted_value(%{protein_g: g, kcal: kcal}, "most_protein_per_kcal") when kcal != nil,
    do: "≈ " <> gettext("%{n} g protein per 100 kcal", n: Float.round(g * 100 / kcal, 1))

  defp sorted_value(_meal, _sort), do: nil

  defp sorts do
    [
      {gettext("A–Z"), "title"},
      {gettext("Least cooked"), "least_cooked"},
      {gettext("Most cooked"), "most_cooked"},
      {gettext("Longest since cooked"), "longest_ago"},
      {gettext("Fewest ingredients"), "fewest_ingredients"},
      {gettext("Fewest calories"), "fewest_kcal"},
      {gettext("Most protein"), "most_protein"},
      {gettext("Most protein per calorie"), "most_protein_per_kcal"}
    ]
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

      <.form
        for={%{}}
        id="meal-search"
        phx-change="search"
        phx-submit="search"
        class="flex gap-2"
      >
        <.input
          type="select"
          name="sort"
          value={@sort}
          options={sorts()}
          aria-label={gettext("Sort meals")}
          class="select w-auto"
          wrapper_class="fieldset mb-2 order-last"
        />
        <.input
          type="search"
          name="q"
          value={@query}
          placeholder={gettext("Search meals or ingredients")}
          autocomplete="off"
          phx-debounce="200"
          class="input w-full"
          wrapper_class="fieldset mb-2 grow"
        />
      </.form>

      <ul
        id="meals"
        phx-update="stream"
        class="menu w-full rounded-box border border-base-300 bg-base-100 text-base"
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
            {meal.title}
            <span class="flex items-center gap-2">
              <.cooked
                :if={@sort == "longest_ago"}
                meal={meal}
                class="whitespace-nowrap text-sm font-normal tabular-nums text-base-content/60"
              />
              <%!-- What the list is sorted by, marked as Claude's estimate --%>
              <span
                :if={sorted_value(meal, @sort)}
                class="whitespace-nowrap text-sm font-normal tabular-nums text-base-content/60"
                title={gettext("Estimated by Claude from the ingredients, per serving. Approximate.")}
              >
                <.icon name="hero-sparkles-mini" class="size-3.5 align-[-2px]" />
                {sorted_value(meal, @sort)}
              </span>
              <span
                :if={meal.ingredient_count == 0}
                class="badge badge-warning badge-soft badge-sm whitespace-nowrap"
              >
                {gettext("No ingredients")}
              </span>
              <.icon name="hero-chevron-right-mini" class="size-5 text-base-content/40" />
            </span>
          </.link>
        </li>
      </ul>

      <nav :if={@pages > 1} id="meal-pages" class="join mx-auto flex w-fit">
        <.link
          patch={meals_path(@query, @sort, @page - 1)}
          class={["join-item btn", @page == 1 && "btn-disabled"]}
          aria-label={gettext("Previous page")}
        >
          <.icon name="hero-chevron-left-mini" class="size-5" />
        </.link>
        <span class="join-item btn pointer-events-none">
          {gettext("Page %{page} of %{pages}", page: @page, pages: @pages)}
        </span>
        <.link
          patch={meals_path(@query, @sort, @page + 1)}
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
