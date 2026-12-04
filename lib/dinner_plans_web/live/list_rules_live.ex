defmodule DinnerPlansWeb.ListRulesLive do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.Ingredient

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)
    {:ok, load(socket)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket),
    do: {:noreply, load(socket)}

  defp load(socket) do
    scope = socket.assigns.current_scope

    socket
    |> assign(:lists, Kitchen.list_bring_lists!(query: [sort: :name], scope: scope))
    |> assign(:ingredient_names, ingredient_names(scope))
    |> assign(:matches, %{})
    |> load_rules()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:list_rules}>
      <section class="space-y-4">
        <h1 class="text-2xl font-semibold tracking-tight">{gettext("List rules")}</h1>
        <h2 class="text-xl font-semibold tracking-tight">{gettext("Always add")}</h2>
        <p class="text-sm text-base-content/60">
          {gettext("Added to the week's shopping list, whatever's for dinner.")}
        </p>

        <.ingredient_list
          id="always_add"
          kind="always_add"
          items={@always_add}
          matches={@matches["always_add"] || []}
          lists={@lists}
          placeholder={gettext("e.g. Milk")}
          label={gettext("Item to always add")}
          empty={gettext("Nothing always added yet. Add milk, eggs, butter…")}
        />
      </section>

      <section class="mt-10 space-y-4">
        <h2 class="text-xl font-semibold tracking-tight">{gettext("Have at home")}</h2>
        <p class="text-sm text-base-content/60">
          {gettext(
            "What you usually have at home. It waits unticked on the week's shopping list: tick it when you run low."
          )}
        </p>
        <.ingredient_list
          id="leave_off"
          kind="leave_off"
          items={@leave_off}
          matches={@matches["leave_off"] || []}
          lists={@lists}
          placeholder={gettext("e.g. Flour")}
          label={gettext("Item you have at home")}
          empty={gettext("Nothing at home yet. Add flour, oil, spices…")}
        />
      </section>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Suggest">
        // A tap on a suggestion adds it; arrows highlight one and Enter adds that.
        import {options, step, highlight} from "@/js/combobox"
        export default {
          mounted() {
            this.active = -1
            const box = () => this.el.querySelector("[name=name]")
            const add = name => {
              box().value = name
              this.active = -1
              this.el.requestSubmit()
            }
            // Keep focus in the box, so the menu stays open long enough to be tapped.
            this.el.addEventListener("mousedown", e => {
              if (e.target.closest("[data-suggestion]")) e.preventDefault()
            })
            this.el.addEventListener("click", e => {
              const opt = e.target.closest("[data-suggestion]")
              if (opt) add(opt.dataset.suggestion)
            })
            this.el.addEventListener("input", () => { this.active = -1 })
            this.el.addEventListener("keydown", e => {
              const opts = options(this)
              if (e.key === "ArrowDown" || e.key === "ArrowUp") {
                e.preventDefault()
                step(this, box(), e.key)
              } else if (e.key === "Enter" && opts[this.active]) {
                e.preventDefault()
                add(opts[this.active].dataset.suggestion)
              }
            })
          },
          updated() { highlight(this, this.el.querySelector("[name=name]")) }
        }
      </script>
    </Layouts.app>
    """
  end

  attr :id, :string, required: true
  attr :kind, :string, required: true
  attr :items, :list, required: true
  attr :matches, :list, required: true
  attr :lists, :list, required: true
  attr :placeholder, :string, required: true
  attr :label, :string, required: true
  attr :empty, :string, required: true

  # An add box and a list of ingredients, each with its shop; for always add and leave off.
  # Our own suggestion menu, not a <datalist>: iOS doesn't show one in the installed app.
  defp ingredient_list(assigns) do
    ~H"""
    <.form
      for={%{}}
      id={"add-#{@kind}"}
      phx-submit="add"
      phx-change="suggest"
      phx-hook=".Suggest"
      class="flex items-center gap-2"
    >
      <.input type="hidden" name="kind" value={@kind} />
      <div class="group/add relative min-w-0 flex-1">
        <.input
          type="text"
          name="name"
          value=""
          placeholder={@placeholder}
          aria-label={@label}
          role="combobox"
          aria-autocomplete="list"
          aria-controls={"#{@kind}-suggestions"}
          aria-expanded={to_string(@matches != [])}
          autocomplete="off"
          required
          wrapper_class={nil}
          class="input w-full"
        />
        <ul
          :if={@matches != []}
          id={"#{@kind}-suggestions"}
          role="listbox"
          class="menu absolute inset-x-0 top-full z-20 mt-1 hidden w-full rounded-box border border-base-300 bg-base-100 p-1 shadow-lg group-focus-within/add:flex"
        >
          <li :for={{name, i} <- Enum.with_index(@matches)}>
            <button
              type="button"
              id={"#{@kind}-suggestion-#{i}"}
              role="option"
              tabindex="-1"
              data-suggestion={name}
            >
              {name}
            </button>
          </li>
        </ul>
      </div>
      <.button variant="primary" class="btn-square shrink-0" aria-label={gettext("Add")}>
        <.icon name="hero-plus-mini" class="size-5" />
      </.button>
    </.form>

    <ul id={@id} class="list rounded-box border border-base-300 bg-base-100">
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
          phx-click={
            JS.push("remove", value: %{kind: @kind, ingredient: item.id})
            |> JS.hide(
              to: "##{@kind}-#{item.id}",
              transition: {"ease-out duration-200", "opacity-100", "opacity-0"}
            )
          }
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
      if kind == "leave_off",
        do: Kitchen.mark_leave_off!(name, scope: scope),
        else: Kitchen.mark_always_add!(name, scope: scope)
    end

    {:noreply,
     socket
     |> assign(:ingredient_names, ingredient_names(scope))
     |> update(:matches, &Map.delete(&1, kind))
     |> load_rules()
     |> push_event("reset-form", %{id: "add-#{kind}"})}
  end

  def handle_event("suggest", %{"kind" => kind, "name" => name}, socket) do
    {:noreply,
     update(
       socket,
       :matches,
       &Map.put(&1, kind, Ingredient.matches(name, socket.assigns.ingredient_names))
     )}
  end

  def handle_event("remove", %{"ingredient" => id, "kind" => kind}, socket) do
    scope = socket.assigns.current_scope
    ingredient = Kitchen.get_ingredient!(id, scope: scope)

    if kind == "leave_off",
      do: Kitchen.set_leave_off!(ingredient, false, scope: scope),
      else: Kitchen.set_always_add!(ingredient, false, scope: scope)

    {:noreply, load_rules(socket)}
  end

  def handle_event("set_store", %{"ingredient" => id, "store" => list_id}, socket) do
    id
    |> Kitchen.get_ingredient!(scope: socket.assigns.current_scope)
    |> Kitchen.set_ingredient_store!(if(list_id != "", do: list_id),
      scope: socket.assigns.current_scope
    )

    {:noreply, load_rules(socket)}
  end

  defp load_rules(socket) do
    opts = [load: :name, query: [sort: :name], scope: socket.assigns.current_scope]

    socket
    |> assign(:always_add, Kitchen.list_always_add!(opts))
    |> assign(:leave_off, Kitchen.list_leave_off!(opts))
  end

  # mark_always_add and mark_leave_off find the ingredient by either language's name.
  defp ingredient_names(scope),
    do: Ingredient.aliases(Kitchen.list_ingredients!(load: :name, scope: scope))
end
