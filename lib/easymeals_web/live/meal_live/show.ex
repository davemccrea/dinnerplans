defmodule EasymealsWeb.MealLive.Show do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.Ingredient

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    meal = Kitchen.get_meal!(id, load: [meal_ingredients: :ingredient, files: []])
    {:ok, socket |> assign(:page_title, meal.title) |> assign(:meal, meal)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="flex items-start justify-between gap-4">
        <h1 class="text-2xl font-semibold tracking-tight">{@meal.title}</h1>
        <div class="flex shrink-0 gap-2">
          <.link
            id="edit-meal"
            navigate={~p"/meals/#{@meal}/edit"}
            class="rounded-full border border-base-300 px-4 py-2 text-sm font-medium transition hover:bg-base-200"
          >
            {gettext("Edit")}
          </.link>
          <button
            id="delete-meal"
            phx-click="delete"
            data-confirm={gettext("Delete this meal?")}
            class="rounded-full px-3 py-2 text-sm font-medium text-error transition hover:bg-error/10"
          >
            {gettext("Delete")}
          </button>
        </div>
      </div>

      <section :if={@meal.meal_ingredients != []} id="meal-ingredients">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Ingredients")}</h2>
        <ul class="divide-y divide-base-300 rounded-2xl border border-base-300">
          <li :for={row <- @meal.meal_ingredients} class="flex justify-between gap-4 px-4 py-2.5">
            <span>{Ingredient.name(row.ingredient)}</span>
            <span class="text-base-content/60">{row.amount}</span>
          </li>
        </ul>
      </section>

      <section :if={@meal.links != []} id="meal-links">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Links")}</h2>
        <div class="flex flex-wrap gap-2">
          <a
            :for={link <- @meal.links}
            href={link}
            target="_blank"
            rel="noopener noreferrer"
            class="inline-flex items-center gap-1.5 rounded-full border border-base-300 px-3 py-1.5 text-sm transition hover:bg-base-200"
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
            class="inline-flex items-center gap-1.5 rounded-full border border-base-300 px-3 py-1.5 text-sm transition hover:bg-base-200"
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
    Kitchen.destroy_meal!(socket.assigns.meal)
    {:noreply, push_navigate(socket, to: ~p"/meals")}
  end

  defp file_icon(%{content_type: "application/pdf"}), do: "hero-document-text-mini"
  defp file_icon(_file), do: "hero-photo-mini"
end
