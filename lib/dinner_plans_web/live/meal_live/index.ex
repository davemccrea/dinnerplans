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
    sort = if List.keymember?(sorts(), params["sort"], 0), do: params["sort"], else: "title"
    order = if params["order"] in ~w(asc desc), do: params["order"], else: default_order(sort)

    page =
      case Integer.parse(params["page"] || "") do
        {n, ""} when n > 0 -> n
        _ -> 1
      end

    {:noreply, socket |> assign(sort: sort, order: order) |> load(q, page)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket),
    do: {:noreply, load(socket, socket.assigns.query, socket.assigns.page)}

  defp load(socket, q, page) do
    today = DinnerPlans.Accounts.today(socket.assigns.current_scope)

    meals =
      Kitchen.search_meals!(
        q,
        %{sort: socket.assigns.sort, order: socket.assigns.order, today: today},
        page: [limit: @per_page, offset: (page - 1) * @per_page, count: true],
        load: [:ingredient_count, last_cooked_on: %{today: today}, times_cooked: %{today: today}],
        scope: socket.assigns.current_scope
      )

    socket
    |> assign(query: q, page: page, pages: max(ceil(meals.count / @per_page), 1))
    |> stream(:meals, meals.results, reset: true)
  end

  @impl true
  def handle_event("search", %{"q" => q} = params, socket) do
    %{sort: sort, order: order} = socket.assigns
    # A new field starts in its natural direction.
    {sort, order} =
      if params["sort"] in [nil, sort], do: {sort, order}, else: {params["sort"], nil}

    {:noreply, push_patch(socket, to: meals_path(q, sort, order, 1), replace: true)}
  end

  defp meals_path(q, sort, order, page) do
    order = if order != default_order(sort), do: order

    params =
      Enum.reject([q: q, sort: sort, order: order, page: page], fn {_, v} ->
        v in [nil, "", "title", 1]
      end)

    ~p"/meals?#{params}"
  end

  defp flip("asc"), do: "desc"
  defp flip("desc"), do: "asc"

  defp default_order(sort), do: List.keyfind(sorts(), sort, 0) |> elem(4)

  defp order_label(sort, "asc"), do: List.keyfind(sorts(), sort, 0) |> elem(2)
  defp order_label(sort, "desc"), do: List.keyfind(sorts(), sort, 0) |> elem(3)

  # What the list is sorted by; the ≈ ones are Claude's estimates.
  defp sort_value(%{kcal: kcal}, "kcal") when kcal != nil,
    do: "≈ " <> gettext("%{n} kcal", n: kcal)

  defp sort_value(%{protein_g: g}, "protein_g") when g != nil,
    do: "≈ " <> gettext("%{n} g", n: g)

  defp sort_value(%{protein_g: g, kcal: kcal}, "protein_per_100_kcal") when kcal != nil,
    do: "≈ " <> gettext("%{n} g/100 kcal", n: Float.round(g * 100 / kcal, 1))

  defp sort_value(%{times_cooked: 0}, "times_cooked"), do: gettext("Never cooked")

  defp sort_value(%{times_cooked: n}, "times_cooked"),
    do: ngettext("Cooked once", "Cooked %{count} times", n)

  defp sort_value(%{last_cooked_on: nil}, "last_cooked_on"), do: gettext("Never cooked")

  defp sort_value(%{ingredient_count: n}, "ingredient_count") when n > 0,
    do: ngettext("1 ingredient", "%{count} ingredients", n)

  defp sort_value(_meal, _sort), do: nil

  # {field, label, ascending label, descending label, natural order}, in menu order
  defp sorts do
    [
      {"title", gettext("Name"), gettext("A–Z"), gettext("Z–A"), "asc"},
      {"times_cooked", gettext("Times cooked"), gettext("Least"), gettext("Most"), "desc"},
      {"last_cooked_on", gettext("Last cooked"), gettext("Longest ago"), gettext("Most recent"),
       "asc"},
      {"ingredient_count", gettext("Ingredients"), gettext("Fewest"), gettext("Most"), "asc"},
      {"kcal", gettext("Calories"), gettext("Fewest"), gettext("Most"), "asc"},
      {"protein_g", gettext("Protein"), gettext("Least"), gettext("Most"), "desc"},
      {"protein_per_100_kcal", gettext("Protein per calorie"), gettext("Least"), gettext("Most"),
       "desc"}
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
        <div class="order-last flex gap-1">
          <.input
            type="select"
            name="sort"
            value={@sort}
            options={for {field, label, _, _, _} <- sorts(), do: {label, field}}
            aria-label={gettext("Sort meals by")}
            class="select w-auto"
            wrapper_class="fieldset mb-2"
          />
          <.link
            id="meal-order"
            patch={meals_path(@query, @sort, flip(@order), 1)}
            replace
            class="btn btn-ghost mt-1 gap-1 font-normal transition-transform active:scale-95"
            title={gettext("Reverse order")}
          >
            <.icon
              name="hero-arrow-down-mini"
              class={["size-4 transition-transform", @order == "asc" && "rotate-180"]}
            />
            {order_label(@sort, @order)}
          </.link>
        </div>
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
                :if={@sort == "last_cooked_on"}
                meal={meal}
                class="whitespace-nowrap text-sm font-normal tabular-nums text-base-content/60"
              />
              <span
                :if={sort_value(meal, @sort)}
                class="whitespace-nowrap text-sm font-normal tabular-nums text-base-content/60"
                title={
                  @sort in ~w(kcal protein_g protein_per_100_kcal) &&
                    gettext("Estimated by Claude from the ingredients, per serving. Approximate.")
                }
              >
                {sort_value(meal, @sort)}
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
          patch={meals_path(@query, @sort, @order, @page - 1)}
          class={["join-item btn", @page == 1 && "btn-disabled"]}
          aria-label={gettext("Previous page")}
        >
          <.icon name="hero-chevron-left-mini" class="size-5" />
        </.link>
        <span class="join-item btn pointer-events-none">
          {gettext("Page %{page} of %{pages}", page: @page, pages: @pages)}
        </span>
        <.link
          patch={meals_path(@query, @sort, @order, @page + 1)}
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
