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
    |> assign(:matches, %{})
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
          matches={@matches["staple"] || []}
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
          matches={@matches["pantry"] || []}
          lists={@lists}
          placeholder={gettext("e.g. Flour")}
          label={gettext("Item usually at home")}
          empty={gettext("Nothing kept at home yet. Add flour, oil, spices…")}
        />
      </section>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Suggest">
        // A tap on a suggestion adds it; arrows highlight one and Enter adds that.
        export default {
          mounted() {
            this.active = -1
            const box = () => this.el.querySelector("[name=name]")
            const options = () => [...this.el.querySelectorAll("[data-suggestion]")]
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
              const opts = options()
              if (e.key === "ArrowDown" || e.key === "ArrowUp") {
                e.preventDefault()
                const step = e.key === "ArrowDown" ? 1 : -1
                this.active = Math.max(-1, Math.min(opts.length - 1, this.active + step))
                this.highlight()
              } else if (e.key === "Enter" && opts[this.active]) {
                e.preventDefault()
                add(opts[this.active].dataset.suggestion)
              }
            })
          },
          updated() { this.highlight() },
          highlight() {
            const opts = [...this.el.querySelectorAll("[data-suggestion]")]
            if (this.active >= opts.length) this.active = -1
            opts.forEach((o, i) => {
              o.classList.toggle("menu-active", i === this.active)
              o.setAttribute("aria-selected", i === this.active)
            })
            const box = this.el.querySelector("[name=name]")
            if (this.active >= 0) box.setAttribute("aria-activedescendant", opts[this.active].id)
            else box.removeAttribute("aria-activedescendant")
          }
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

  # An add box and a list of ingredients, each with its shop; for staples and pantry.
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
      if kind == "pantry",
        do: Kitchen.add_pantry!(name, scope: scope),
        else: Kitchen.add_staple!(name, scope: scope)
    end

    {:noreply,
     socket
     |> assign(:ingredient_names, ingredient_names(scope))
     |> update(:matches, &Map.delete(&1, kind))
     |> load_staples()
     |> push_event("reset-form", %{id: "add-#{kind}"})}
  end

  def handle_event("suggest", %{"kind" => kind, "name" => name}, socket) do
    {:noreply,
     update(socket, :matches, &Map.put(&1, kind, matches(name, socket.assigns.ingredient_names)))}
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

  # Each name as shown, with both languages' names lowercased: add_staple and
  # add_pantry find the ingredient by either.
  defp ingredient_names(scope) do
    for ingredient <- Kitchen.list_ingredients!(load: :name, scope: scope),
        do:
          {ingredient.name,
           Enum.uniq(
             Enum.map([ingredient.name | Map.values(ingredient.names)], &String.downcase/1)
           )}
  end

  # Known ingredients containing what's typed, the ones starting with it first.
  defp matches(typed, names) do
    query = String.downcase(String.trim(typed))

    if query == "",
      do: [],
      else:
        for(
          {name, aliases} <- names,
          Enum.any?(aliases, &String.contains?(&1, query)),
          do: {!Enum.any?(aliases, &String.starts_with?(&1, query)), name}
        )
        |> Enum.sort()
        |> Enum.map(&elem(&1, 1))
        |> Enum.uniq()
        |> Enum.take(6)
  end
end
