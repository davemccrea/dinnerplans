defmodule DinnerPlansWeb.StaplesLive do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)
    {:ok, socket |> assign(:page_title, gettext("Regulars")) |> load()}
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
        <h1 class="text-2xl font-semibold tracking-tight">{gettext("Regulars")}</h1>
        <h2 class="text-xl font-semibold tracking-tight">{gettext("Every week")}</h2>
        <p class="text-sm text-base-content/60">
          {gettext(
            "What you buy most weeks, whatever's for dinner. They go out with the week's shopping list."
          )}
        </p>

        <.ingredient_list
          id="staples"
          kind="staple"
          items={@staples}
          lists={@lists}
          placeholder={gettext("e.g. Milk")}
          label={gettext("Weekly item")}
          empty={gettext("Nothing bought every week yet. Add milk, eggs, butter…")}
        />
      </section>

      <section class="mt-10 space-y-4">
        <h2 class="text-xl font-semibold tracking-tight">{gettext("Usually at home")}</h2>
        <p class="text-sm text-base-content/60">
          {gettext(
            "What you usually have at home. It stays unticked on the week's shopping list, for when you run low."
          )}
        </p>
        <.ingredient_list
          id="pantry"
          kind="pantry"
          items={@pantry}
          lists={@lists}
          placeholder={gettext("e.g. Flour")}
          label={gettext("Item usually at home")}
          empty={gettext("Nothing kept at home yet. Add flour, oil, spices…")}
        />
      </section>
      <datalist id="ingredient-names">
        <option :for={name <- @ingredient_names} value={name} />
      </datalist>
    </Layouts.app>
    """
  end

  attr :id, :string, required: true
  attr :kind, :string, required: true
  attr :items, :list, required: true
  attr :lists, :list, required: true
  attr :placeholder, :string, required: true
  attr :label, :string, required: true
  attr :empty, :string, required: true

  # An add box and a list of ingredients, each with its shop; for staples and pantry.
  defp ingredient_list(assigns) do
    ~H"""
    <.form for={%{}} id={"add-#{@kind}"} phx-submit="add" class="flex items-center gap-2">
      <.input type="hidden" name="kind" value={@kind} />
      <.input
        type="text"
        name="name"
        value=""
        list="ingredient-names"
        placeholder={@placeholder}
        aria-label={@label}
        autocomplete="off"
        required
        wrapper_class="min-w-0 flex-1"
        class="input w-full"
      />
      <.button variant="primary" class="btn-square shrink-0" aria-label={gettext("Add")}>
        <.icon name="hero-plus-mini" class="size-5" />
      </.button>
    </.form>

    <ul id={@id} class="list rounded-box border border-base-300">
      <li :for={item <- @items} id={"#{@kind}-#{item.id}"} class="list-row items-center py-2">
        <span class="list-col-grow truncate">{item.name}</span>
        <.form for={%{}} phx-change="set_store" id={"store-form-#{item.id}"}>
          <.input type="hidden" name="ingredient" value={item.id} />
          <.input
            type="select"
            name="store"
            value={item.store_list_id}
            prompt={gettext("Default list")}
            options={Enum.map(@lists, &{&1.name, &1.id})}
            aria-label={gettext("Shop")}
            wrapper_class={nil}
            class="select select-sm w-auto max-w-40 pointer-coarse:select-md"
          />
        </.form>
        <.button
          id={"remove-#{@kind}-#{item.id}"}
          variant="ghost"
          class="btn-square btn-sm text-base-content/40 hover:text-error"
          phx-click="remove"
          phx-value-kind={@kind}
          phx-value-ingredient={item.id}
          aria-label={gettext("Remove %{name}", name: item.name)}
        >
          <.icon name="hero-x-mark-mini" class="size-4" />
        </.button>
      </li>
      <li
        :if={@items == []}
        id={"no-#{@id}"}
        class="px-4 py-6 text-center text-sm text-base-content/60"
      >
        {@empty}
      </li>
    </ul>
    """
  end

  @impl true
  def handle_event("add", %{"name" => name, "kind" => kind}, socket) do
    scope = socket.assigns.current_scope

    if String.trim(name) != "" do
      if kind == "pantry",
        do: Kitchen.add_pantry!(name, scope: scope),
        else: Kitchen.add_staple!(name, scope: scope)
    end

    {:noreply,
     socket
     |> assign(:ingredient_names, ingredient_names(scope))
     |> load_staples()
     |> push_event("reset-form", %{id: "add-#{kind}"})}
  end

  def handle_event("remove", %{"ingredient" => id, "kind" => kind}, socket) do
    scope = socket.assigns.current_scope
    ingredient = Kitchen.get_ingredient!(id, scope: scope)

    if kind == "pantry",
      do: Kitchen.set_pantry!(ingredient, false, scope: scope),
      else: Kitchen.set_staple!(ingredient, false, scope: scope)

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
    opts = [load: :name, query: [sort: :name], scope: socket.assigns.current_scope]

    socket
    |> assign(:staples, Kitchen.list_staples!(opts))
    |> assign(:pantry, Kitchen.list_pantry!(opts))
  end

  # Both languages' names: add_staple and add_pantry find the ingredient by either.
  defp ingredient_names(scope) do
    Kitchen.list_ingredients!(load: :name, scope: scope)
    |> Enum.flat_map(&[&1.name | Map.values(&1.names)])
    |> Enum.uniq()
    |> Enum.sort()
  end
end
