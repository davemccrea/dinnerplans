defmodule DinnerPlansWeb.MealLive.Show do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Claude
  alias DinnerPlans.Kitchen

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    if connected?(socket), do: Kitchen.subscribe(socket.assigns.current_scope)
    scope = socket.assigns.current_scope
    meal = Kitchen.get_meal!(id, load: load(scope), scope: scope)

    # An older meal waits for the hourly run; opening it starts its estimate now. The job
    # checks again before asking Claude, so two people opening it make one call.
    if connected?(socket) and nutrition_state(meal) == :pending,
      do: AshOban.run_trigger(meal, :estimate_nutrition, tenant: scope.household_id)

    {:ok, assign(socket, :meal, meal)}
  end

  # Someone else in the household changed something; this meal may be gone.
  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{topic: "kitchen:" <> _}, socket) do
    case Kitchen.get_meal(socket.assigns.meal.id,
           load: load(socket.assigns.current_scope),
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

      <section :if={nutrition_state(@meal)} id="meal-nutrition">
        <h2 class="mb-2 flex items-baseline justify-between gap-4 text-sm font-medium text-base-content/60">
          {gettext("Nutrition")}
          <span class="font-normal">
            {ngettext("Per serving · serves 1", "Per serving · serves %{count}", @meal.serves)}
          </span>
        </h2>
        <div class="rounded-box border border-base-300 bg-base-100">
          <div :if={@meal.kcal} class="flex flex-wrap items-end justify-between gap-x-6 gap-y-4 p-4">
            <p id="meal-kcal" class="leading-none">
              <span class="text-3xl font-semibold tracking-tight tabular-nums">
                ≈ {@meal.kcal}
              </span>
              <span class="ml-1 text-sm text-base-content/60">{gettext("kcal")}</span>
            </p>
            <dl class="grid grid-cols-4 gap-x-5 text-sm">
              <div :for={{label, grams, colour} <- macros(@meal)} class="min-w-0">
                <dt class="flex items-center gap-1.5 text-xs text-base-content/60">
                  <span class={["size-2 shrink-0 rounded-full", colour]}></span>{label}
                </dt>
                <dd class="mt-0.5 font-medium tabular-nums">{gettext("%{n} g", n: grams)}</dd>
              </div>
            </dl>
          </div>
          <%!-- While Claude works, the card's shape, so the numbers land without a jump --%>
          <div
            :if={nutrition_state(@meal) == :pending}
            id="meal-nutrition-pending"
            class="flex flex-wrap items-end justify-between gap-x-6 gap-y-4 p-4"
            aria-hidden="true"
          >
            <div class="skeleton h-8 w-28"></div>
            <div class="grid grid-cols-4 gap-x-5">
              <div :for={_ <- 1..4} class="space-y-1.5">
                <div class="skeleton h-3 w-12"></div>
                <div class="skeleton h-4 w-8"></div>
              </div>
            </div>
          </div>
          <div :if={nutrition_state(@meal) == :pending} class="skeleton mx-4 h-1.5 rounded-full">
          </div>
          <%!-- Where the calories come from: 4 kcal per gram of protein and carbs, 9 of fat --%>
          <div
            :if={@meal.kcal && energy(@meal) != []}
            class="mx-4 flex h-1.5 gap-0.5 overflow-hidden rounded-full"
            role="img"
            aria-label={gettext("Share of calories from protein, carbs and fat")}
          >
            <span
              :for={{share, colour} <- energy(@meal)}
              class={["h-full first:rounded-l-full last:rounded-r-full", colour]}
              style={"width: #{share}%"}
            ></span>
          </div>
          <p
            :if={@meal.kcal}
            class="flex items-center gap-1.5 px-4 pt-3 pb-3 text-xs text-base-content/50"
          >
            <.icon name="hero-sparkles-mini" class="size-3.5 shrink-0" />
            {gettext("Estimated by Claude from the ingredients. Approximate.")}
          </p>
          <p
            :if={nutrition_state(@meal) == :pending}
            class="flex items-center gap-1.5 px-4 pt-3 pb-3 text-xs text-base-content/50"
          >
            <span class="loading loading-spinner loading-xs"></span>
            {gettext("Claude is estimating the nutrition…")}
          </p>
          <p
            :if={nutrition_state(@meal) == :failed}
            id="meal-nutrition-failed"
            class="flex items-center gap-1.5 p-4 text-sm text-base-content/60"
          >
            <.icon name="hero-exclamation-circle-mini" class="size-4 shrink-0" />
            {gettext(
              "Claude couldn't estimate this meal. It tries again when the ingredients change."
            )}
          </p>
        </div>
      </section>

      <section :if={@meal.notes} id="meal-notes">
        <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Notes")}</h2>
        <%!-- Inline, so pre-line doesn't show the template's newlines --%>
        <p
          class="rounded-box border border-base-300 bg-base-100 p-4 whitespace-pre-line"
          phx-no-format
        >{@meal.notes}</p>
      </section>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("delete", _params, socket) do
    Kitchen.destroy_meal!(socket.assigns.meal, scope: socket.assigns.current_scope)
    {:noreply, push_navigate(socket, to: ~p"/meals")}
  end

  # Only for a meal with ingredients: :ready with numbers; :pending while the job works
  # (Claude on); :failed once Claude gave up; otherwise nil.
  defp nutrition_state(meal) do
    cond do
      not Enum.any?(meal.meal_ingredients, &is_nil(&1.heading)) -> nil
      meal.kcal -> :ready
      meal.nutrition_estimated_at -> :failed
      Claude.enabled?() -> :pending
      true -> nil
    end
  end

  defp macros(meal) do
    [
      {gettext("Protein"), meal.protein_g, "bg-primary"},
      {gettext("Carbs"), meal.carbs_g, "bg-secondary"},
      {gettext("Fat"), meal.fat_g, "bg-accent"},
      {gettext("Fiber"), meal.fiber_g, "bg-base-content/30"}
    ]
  end

  defp energy(meal) do
    kcal = [meal.protein_g * 4, meal.carbs_g * 4, meal.fat_g * 9]
    total = Enum.sum(kcal)

    if total > 0,
      do:
        Enum.zip(
          Enum.map(kcal, &Float.round(&1 * 100 / total, 1)),
          ~w(bg-primary bg-secondary bg-accent)
        ),
      else: []
  end

  defp file_icon(%{content_type: "application/pdf"}), do: "hero-document-text-mini"
  defp file_icon(_file), do: "hero-photo-mini"

  defp load(scope) do
    [
      last_cooked_on: %{today: DinnerPlans.Accounts.today(scope)},
      meal_ingredients: :ingredient_name,
      files: []
    ]
  end
end
