defmodule EasymealsWeb.StaplesLive do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, gettext("Staples"))
     |> assign(:lists, Kitchen.list_bring_lists!(query: [sort: :name]))
     |> assign(:ingredient_names, ingredient_names())
     |> load_staples()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:staples}>
      <section class="space-y-4">
        <div class="flex items-center justify-between gap-4">
          <h1 class="text-2xl font-semibold tracking-tight">{gettext("Staples")}</h1>
          <.button
            :if={@staples != []}
            id="send-staples"
            variant="primary"
            class="shrink-0"
            phx-click="send"
            phx-disable-with={gettext("Adding…")}
          >
            {gettext("Add staples to Bring!")}
          </.button>
        </div>
        <p class="text-sm text-base-content/60">
          {gettext("What you buy most weeks, whatever's for dinner.")}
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
                options={Enum.map(@lists, &{&1.name, &1.uuid})}
                aria-label={gettext("Shop")}
                wrapper_class={nil}
                class="select select-sm"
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
    if String.trim(name) != "", do: Kitchen.add_staple!(name)
    {:noreply, socket |> assign(:ingredient_names, ingredient_names()) |> load_staples()}
  end

  def handle_event("remove", %{"ingredient" => id}, socket) do
    id |> Kitchen.get_ingredient!() |> Kitchen.set_staple!(false)
    {:noreply, load_staples(socket)}
  end

  def handle_event("set_store", %{"ingredient" => id, "store" => uuid}, socket) do
    id |> Kitchen.get_ingredient!() |> Kitchen.set_ingredient_store!(if(uuid != "", do: uuid))
    {:noreply, load_staples(socket)}
  end

  def handle_event("send", _params, socket) do
    socket =
      case Kitchen.send_staples() do
        :ok ->
          put_flash(socket, :info, gettext("Staples added to Bring!"))

        {:error, error} ->
          put_flash(
            socket,
            :error,
            gettext("Couldn't add staples: %{error}", error: error_message(error))
          )
      end

    {:noreply, socket}
  end

  defp load_staples(socket) do
    assign(socket, :staples, Kitchen.list_staples!(load: :name, query: [sort: :name]))
  end

  defp ingredient_names do
    Kitchen.list_ingredients!(load: :name, query: [sort: :name])
    |> Enum.map(& &1.name)
    |> Enum.uniq()
  end
end
