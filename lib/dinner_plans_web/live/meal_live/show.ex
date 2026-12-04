defmodule DinnerPlansWeb.MealLive.Show do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen

  @load [:last_cooked_on, meal_ingredients: :ingredient_name, files: []]

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)
    meal = Kitchen.get_meal!(id, load: @load, scope: socket.assigns.current_scope)
    {:ok, assign(socket, :meal, meal)}
  end

  # Someone else in the household changed something; this meal may be gone.
  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket) do
    case Kitchen.get_meal(socket.assigns.meal.id,
           load: @load,
           scope: socket.assigns.current_scope
         ) do
      {:ok, meal} -> {:noreply, assign(socket, :meal, meal)}
      {:error, _} -> {:noreply, push_navigate(socket, to: ~p"/meals")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:meals}>
      <header>
        <%!-- Up to the list, as an iOS back button; slides back (page_transitions.js).
             -ml-2 cancels the chevron's own left inset so its tip lines up with the title. --%>
        <.link
          id="back-to-meals"
          navigate={~p"/meals"}
          class="-ml-2 mb-1 inline-flex items-center text-sm text-base-content/60 transition-colors hover:text-base-content"
        >
          <.icon name="hero-chevron-left-mini" class="size-5" />
          {gettext("Meals")}
        </.link>
        <div class="flex items-start justify-between gap-4">
          <div>
            <h1 class="text-2xl font-semibold tracking-tight">{@meal.title}</h1>
            <p id="meal-cooked"><.cooked meal={@meal} /></p>
          </div>
          <div class="flex shrink-0 gap-2">
            <.button id="edit-meal" navigate={~p"/meals/#{@meal}/edit"}>
              {gettext("Edit")}
            </.button>
            <.button
              id="delete-meal"
              variant="soft-error"
              phx-click="delete"
              data-confirm={gettext("Delete this meal?")}
            >
              {gettext("Delete")}
            </.button>
          </div>
        </div>
      </header>

      <section :if={@meal.meal_ingredients != []} id="meal-ingredients">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Ingredients")}</h2>
        <ul class="divide-y divide-base-300 overflow-hidden rounded-box border border-base-300 bg-base-100">
          <li
            :for={row <- @meal.meal_ingredients}
            class={[
              "flex items-baseline gap-4 px-4",
              if(row.heading,
                do:
                  "bg-base-200/60 py-2 text-xs font-semibold uppercase tracking-wide text-base-content/60",
                else: "py-2.5"
              )
            ]}
          >
            <span class="min-w-0 flex-1 break-words">{row.heading || row.ingredient_name}</span>
            <span :if={!row.heading} class="shrink-0 text-right tabular-nums text-base-content/60">
              {row.details}
            </span>
          </li>
        </ul>
      </section>

      <section :if={@meal.kcal} id="meal-nutrition">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">
          {gettext("Per serving · serves %{n}", n: @meal.serves)}
        </h2>
        <.nutrition
          meal={@meal}
          full
          class="block rounded-box border border-base-300 bg-base-100 px-4 py-3"
        />
      </section>

      <section :if={@meal.notes} id="meal-notes">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Notes")}</h2>
        <%!-- Inline, so pre-line doesn't show the template's newlines --%>
        <p
          class="rounded-box border border-base-300 bg-base-100 p-4 whitespace-pre-line"
          phx-no-format
        >{@meal.notes}</p>
      </section>

      <section :if={@meal.links != []} id="meal-links">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Links")}</h2>
        <div class="flex flex-wrap gap-2">
          <a
            :for={link <- @meal.links}
            href={link}
            target="_blank"
            rel="noopener noreferrer"
            class="btn btn-sm"
          >
            <.icon name="hero-link-mini" class="size-4 text-base-content/50" />
            {URI.parse(link).host}
          </a>
        </div>
      </section>

      <section :if={@meal.files != []} id="meal-files">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Files")}</h2>
        <div class="flex flex-wrap gap-2">
          <a
            :for={file <- @meal.files}
            id={"file-#{file.id}"}
            href={~p"/files/#{file.id}"}
            target="_blank"
            class="btn btn-sm"
          >
            <.icon name={file_icon(file)} class="size-4 text-base-content/50" />
            {file.filename}
          </a>
        </div>
      </section>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("delete", _params, socket) do
    Kitchen.destroy_meal!(socket.assigns.meal, scope: socket.assigns.current_scope)
    {:noreply, push_navigate(socket, to: ~p"/meals")}
  end

  defp file_icon(%{content_type: "application/pdf"}), do: "hero-document-text-mini"
  defp file_icon(_file), do: "hero-photo-mini"
end
