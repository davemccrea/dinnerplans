defmodule DinnerPlansWeb.StaplesLive do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)
    {:ok, socket |> assign(:page_title, gettext("Staples")) |> load()}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket),
    do: {:noreply, load(socket)}

  defp load(socket) do
    scope = socket.assigns.current_scope

    socket
    |> assign(:lists, Kitchen.list_bring_lists!(query: [sort: :name], scope: scope))
    |> assign(:ingredient_names, ingredient_names(scope))
    |> load_staples()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:staples}>
      <section class="space-y-4">
        <h1 class="text-2xl font-semibold tracking-tight">{gettext("Staples")}</h1>
        <p class="text-sm text-base-content/60">
          {gettext(
            "What you buy most weeks, whatever's for dinner. They go out with the week's shopping list."
          )}
        </p>

        <.form for={%{}} id="add-staple" phx-submit="add" class="flex items-center gap-2">
          <.input
            type="text"
            name="name"
            value=""
            list="ingredient-names"
            placeholder={gettext("e.g. Milk")}
            aria-label={gettext("Staple")}
            autocomplete="off"
            required
            wrapper_class="min-w-0 flex-1"
            class="input w-full"
          />
          <.button variant="primary" class="btn-square shrink-0" aria-label={gettext("Add")}>
            <.icon name="hero-plus-mini" class="size-5" />
          </.button>
          <datalist id="ingredient-names">
            <option :for={name <- @ingredient_names} value={name} />
          </datalist>
        </.form>

        <ul id="staples" class="list rounded-box border border-base-300">
          <li
            :for={staple <- @staples}
            id={"staple-#{staple.id}"}
            class="list-row items-center py-2"
          >
            <span class="list-col-grow truncate">{staple.name}</span>
            <.form for={%{}} phx-change="set_store" id={"store-form-#{staple.id}"}>
              <.input type="hidden" name="ingredient" value={staple.id} />
              <.input
                type="select"
                name="store"
                value={staple.store_list_id}
                prompt={gettext("Default list")}
                options={Enum.map(@lists, &{&1.name, &1.id})}
                aria-label={gettext("Shop")}
                wrapper_class={nil}
                class="select select-sm w-auto max-w-40 pointer-coarse:select-md"
              />
            </.form>
            <.button
              id={"remove-staple-#{staple.id}"}
              variant="ghost"
              class="btn-square btn-sm text-base-content/40 hover:text-error"
              phx-click="remove"
              phx-value-ingredient={staple.id}
              aria-label={gettext("Remove %{name}", name: staple.name)}
            >
              <.icon name="hero-x-mark-mini" class="size-4" />
            </.button>
          </li>
          <li
            :if={@staples == []}
            id="no-staples"
            class="px-4 py-6 text-center text-sm text-base-content/60"
          >
            {gettext("No staples yet. Add milk, eggs, butter…")}
          </li>
        </ul>
      </section>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("add", %{"name" => name}, socket) do
    if String.trim(name) != "", do: Kitchen.add_staple!(name, scope: socket.assigns.current_scope)

    {:noreply,
     socket
     |> assign(:ingredient_names, ingredient_names(socket.assigns.current_scope))
     |> load_staples()
     |> push_event("reset-form", %{id: "add-staple"})}
  end

  def handle_event("remove", %{"ingredient" => id}, socket) do
    id
    |> Kitchen.get_ingredient!(scope: socket.assigns.current_scope)
    |> Kitchen.set_staple!(false, scope: socket.assigns.current_scope)

    {:noreply, load_staples(socket)}
  end

  def handle_event("set_store", %{"ingredient" => id, "store" => list_id}, socket) do
    id
    |> Kitchen.get_ingredient!(scope: socket.assigns.current_scope)
    |> Kitchen.set_ingredient_store!(if(list_id != "", do: list_id),
      scope: socket.assigns.current_scope
    )

    {:noreply, load_staples(socket)}
  end

  defp load_staples(socket) do
    assign(
      socket,
      :staples,
      Kitchen.list_staples!(
        load: :name,
        query: [sort: :name],
        scope: socket.assigns.current_scope
      )
    )
  end

  # Both languages' names: add_staple finds the ingredient by either.
  defp ingredient_names(scope) do
    Kitchen.list_ingredients!(load: :name, scope: scope)
    |> Enum.flat_map(&[&1.name | Map.values(&1.names)])
    |> Enum.uniq()
    |> Enum.sort()
  end
end
