defmodule DinnerPlansWeb.MealLive.Form do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Claude
  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.Ingredient
  alias DinnerPlans.Kitchen.IngredientLine
  alias DinnerPlans.Kitchen.MealFile

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     socket
     |> assign_ingredient_names(socket.assigns.current_scope)
     |> assign(:query, "")
     |> assign(:suggesting, false)
     |> assign(:customizing, nil)
     |> assign(:icon_query, "")
     |> assign(:icons, [])
     |> assign(:pasted, %{})
     |> load(params)
     |> allow_upload(:files,
       accept: Map.keys(MealFile.types()),
       max_entries: 10,
       max_file_size: 20_000_000
     )}
  end

  defp load(socket, %{"id" => id}) do
    meal =
      Kitchen.get_meal!(id,
        load: [meal_ingredients: :ingredient_name, files: []],
        scope: socket.assigns.current_scope
      )

    socket
    |> assign(:heading, gettext("Edit meal"))
    |> assign(:meal, meal)
    |> assign(:files, meal.files)
    |> assign_form(
      Kitchen.form_to_update_meal(meal, as: "meal", scope: socket.assigns.current_scope)
    )
  end

  # A title can come from the week's meal search: "Add “Lasagne” as a new meal".
  defp load(socket, params) do
    socket
    |> assign(:heading, gettext("New meal"))
    |> assign(:meal, nil)
    |> assign(:files, [])
    |> assign_form(
      Kitchen.form_to_create_meal(
        as: "meal",
        params:
          params
          |> Map.take(["title"])
          |> Map.put("serves", household_servings(socket.assigns.current_scope)),
        scope: socket.assigns.current_scope
      )
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:meals}>
      <div class="flex items-center justify-between gap-4">
        <h1 class="text-2xl font-semibold tracking-tight">{@heading}</h1>
        <div class="flex shrink-0 gap-2">
          <.button
            variant="ghost"
            navigate={if @meal, do: ~p"/meals/#{@meal}", else: ~p"/meals"}
          >
            {gettext("Cancel")}
          </.button>
          <%!-- Outside the form, so it names the form it submits --%>
          <.button
            id="save-meal"
            type="submit"
            form="meal-form"
            variant="primary"
          >
            {gettext("Save")}
          </.button>
        </div>
      </div>

      <%!-- novalidate: Ash's errors show instead of the browser's for required and url fields --%>
      <.form
        for={@form}
        id="meal-form"
        phx-change="validate"
        phx-submit="save"
        novalidate
        class="space-y-4"
      >
        <fieldset class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Title")}</legend>
          <.input
            field={@form[:title]}
            id="meal-title"
            placeholder={gettext("e.g. Spaghetti bolognese")}
            autocomplete="off"
            required
            wrapper_class="min-w-0"
            class="input w-full"
          />
        </fieldset>

        <fieldset class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Serves")}</legend>
          <.input
            field={@form[:serves]}
            id="meal-serves"
            type="number"
            min="1"
            max="24"
            inputmode="numeric"
            wrapper_class="min-w-0"
            class="input w-24"
          />
        </fieldset>

        <fieldset
          id="ingredient-rows"
          phx-hook=".IngredientEntry"
          class="fieldset min-w-0 grid-cols-1 gap-2"
        >
          <legend class={[legend_class(), "w-full justify-between"]}>
            {gettext("Ingredients")}
            <button
              :if={length(ingredient_forms(@form)) > 1}
              type="button"
              id="sort-by-section"
              phx-click="sort_by_section"
              class="btn btn-sm btn-ghost -my-1 -mr-3"
            >
              <.icon name="hero-bars-arrow-down-mini" class="size-4" />
              {gettext("Sort by category")}
            </button>
          </legend>
          <%!-- Only for a new list: suggestions on top of a real one would be duplicates --%>
          <button
            :if={Claude.enabled?() and suggestable?(@form)}
            type="button"
            id="suggest-ingredients"
            phx-click="suggest_ingredients"
            disabled={@suggesting}
            class="btn btn-sm btn-soft btn-primary w-fit"
          >
            <span :if={@suggesting} class="loading loading-spinner loading-xs"></span>
            <.icon :if={!@suggesting} name="hero-sparkles-mini" class="size-4" />
            {if @suggesting,
              do: gettext("Suggesting…"),
              else: gettext("Suggest ingredients for %{title}", title: @form[:title].value)}
          </button>
          <%!-- A list to read, with one box to add to it. Each row is a daisyUI .input (a label,
               so a tap anywhere edits the details), stacked with join into one card. An id, so
               the buttons above appearing don't make LiveView swap it, losing Sortable. --%>
          <div id="ingredient-list" class="join join-vertical w-full">
            <.inputs_for :let={row} field={@form[:meal_ingredients]} skip_hidden>
              <label
                id={"ingredient-#{row.index}"}
                for={!heading?(row) && "ingredient-#{row.index}-details"}
                data-row
                class={[
                  "group input join-item h-auto min-h-(--size) w-full flex-wrap gap-0 pr-1 focus-within:z-10",
                  heading?(row) && "bg-base-200"
                ]}
              >
                <%!-- Hidden fields go inside the row, so the join's first/last-child corners hold --%>
                <input
                  :for={{key, value} <- row.hidden}
                  type="hidden"
                  name={Phoenix.HTML.Form.input_name(row, key)}
                  value={value}
                />
                <%!-- Not a <button>: a label hands its clicks to its first button --%>
                <span
                  id={"ingredient-#{row.index}-handle"}
                  role="button"
                  tabindex="0"
                  data-handle
                  aria-label={
                    gettext("Move %{name}; use the arrow keys",
                      name: row[:heading].value || row[:ingredient_name].value
                    )
                  }
                  class="-ml-1 mr-1 flex size-8 shrink-0 cursor-grab touch-none items-center justify-center rounded-field text-base-content/30 hover:text-base-content/60 active:cursor-grabbing"
                >
                  <.icon name="hero-bars-2-mini" class="size-4" />
                </span>
                <input
                  :if={heading?(row)}
                  type="text"
                  id={"ingredient-#{row.index}-heading"}
                  name={row[:heading].name}
                  value={row[:heading].value}
                  aria-label={gettext("Heading")}
                  required
                  autocomplete="off"
                  enterkeyhint="next"
                  data-details
                  class="h-10 min-w-0 flex-1 font-semibold"
                />
                <span
                  :if={!heading?(row)}
                  class="flex w-1/2 min-w-0 shrink-0 items-center gap-2 font-medium"
                >
                  <%!-- Validated on blur, so the custom badge and "Did you mean" don't flicker
                       while typing a new name --%>
                  <input
                    type="text"
                    id={"ingredient-#{row.index}-name"}
                    name={row[:ingredient_name].name}
                    value={row[:ingredient_name].value}
                    aria-label={gettext("Ingredient")}
                    required
                    autocomplete="off"
                    enterkeyhint="next"
                    phx-debounce="blur"
                    data-details
                    class="h-10 min-w-0 flex-1 truncate"
                  />
                  <button
                    :if={custom?(row[:ingredient_name].value, @catalog_names)}
                    type="button"
                    id={"ingredient-#{row.index}-look"}
                    phx-click="customize"
                    phx-value-name={row[:ingredient_name].value}
                    class="badge badge-ghost badge-sm min-w-0 max-w-1/2 cursor-pointer transition-colors hover:badge-primary hover:badge-soft"
                    title={
                      gettext(
                        "Not in Bring!'s catalog: the name stays as typed in every language. Click to choose its icon and category in Bring!"
                      )
                    }
                  >
                    <.icon
                      :if={Map.has_key?(@looks, String.downcase(row[:ingredient_name].value))}
                      name="hero-swatch-micro"
                      class="size-3 shrink-0"
                    />
                    <span class="truncate">
                      {@looks[String.downcase(row[:ingredient_name].value)][:section_name] ||
                        gettext("custom")}
                    </span>
                  </button>
                </span>
                <%!-- Plain inputs: <.input> brings its own <label>, and labels can't nest --%>
                <input
                  :if={!heading?(row)}
                  type="text"
                  id={"ingredient-#{row.index}-details"}
                  name={row[:details].name}
                  value={row[:details].value}
                  placeholder={gettext("Details")}
                  aria-label={gettext("Details for %{name}", name: row[:ingredient_name].value)}
                  autocomplete="off"
                  enterkeyhint="next"
                  data-details
                  class="h-10 min-w-0 flex-1 px-2 text-base-content/70 placeholder:opacity-0 group-hover:placeholder:opacity-100 focus:placeholder:opacity-100"
                />
                <%!-- The ingredient's own rule, saved at once, as in the week's list; after the
                     details, so a tap on the row still focuses them. Stays shown while on. --%>
                <button
                  :if={!heading?(row)}
                  type="button"
                  id={"ingredient-#{row.index}-leave-off"}
                  phx-click="toggle_leave_off"
                  phx-value-name={row[:ingredient_name].value}
                  aria-pressed={to_string(leave_off?(row[:ingredient_name].value, @leave_off_names))}
                  aria-label={gettext("Have at home")}
                  title={gettext("Have at home")}
                  class={[
                    "btn btn-ghost btn-sm btn-square shrink-0",
                    if(leave_off?(row[:ingredient_name].value, @leave_off_names),
                      do: "text-primary",
                      else:
                        "text-base-content/40 pointer-fine:opacity-0 pointer-fine:group-hover:opacity-100 pointer-fine:group-focus-within:opacity-100 focus-visible:opacity-100"
                    )
                  ]}
                >
                  <.icon name="hero-home-mini" class="size-4" />
                </button>
                <%!-- Shows on hover or focus with a mouse; always there on touch screens --%>
                <.remove_button
                  event="remove_row"
                  path={row.name}
                  class="btn-sm pointer-fine:opacity-0 pointer-fine:group-hover:opacity-100 pointer-fine:group-focus-within:opacity-100 focus-visible:opacity-100"
                />
                <p
                  :if={match = suggestion(row[:ingredient_name].value, @ingredient_names)}
                  id={"ingredient-#{row.index}-suggestion"}
                  class="flex basis-full flex-wrap items-center gap-1.5 pb-2 pl-8 text-sm text-warning"
                >
                  <.icon name="hero-light-bulb-mini" class="size-4" />
                  {gettext("Did you mean %{name}?", name: match)}
                  <button
                    type="button"
                    class="btn btn-xs btn-warning btn-soft"
                    phx-click="rename_row"
                    phx-value-path={row.name}
                    phx-value-name={match}
                  >
                    {gettext("Use %{name}", name: match)}
                  </button>
                </p>
              </label>
            </.inputs_for>
            <label class="group/add input join-item w-full focus-within:z-10">
              <.icon name="hero-plus-mini" class="size-4 shrink-0 text-base-content/40" />
              <%!-- Our own suggestion menu, not a <datalist>: Chrome's datalist popup keeps
                   Enter and picks from the page, so neither could add the ingredient --%>
              <input
                type="text"
                id="new-ingredient"
                name="new_ingredient"
                value={@query}
                role="combobox"
                aria-autocomplete="list"
                aria-controls="ingredient-suggestions"
                aria-expanded={to_string(@matches != [])}
                placeholder={gettext("Add ingredient, or paste a list")}
                aria-label={gettext("Add ingredient")}
                autocomplete="off"
                enterkeyhint="enter"
                class="h-10 min-w-0 flex-1"
              />
              <button
                :if={String.trim(@query) != ""}
                type="button"
                id="add-heading"
                data-add-heading
                class="btn btn-ghost btn-xs shrink-0"
              >
                {gettext("Add as heading")}
              </button>
              <ul
                :if={@matches != []}
                id="ingredient-suggestions"
                role="listbox"
                class="menu absolute inset-x-0 top-full z-20 mt-1 hidden w-full rounded-box border border-base-300 bg-base-100 p-1 shadow-lg group-focus-within/add:flex"
              >
                <li :for={{name, i} <- Enum.with_index(@matches)}>
                  <button
                    type="button"
                    id={"ingredient-suggestion-#{i}"}
                    role="option"
                    tabindex="-1"
                    data-suggestion={name}
                  >
                    {name}
                  </button>
                </li>
              </ul>
            </label>
          </div>
          <p :if={@pasted != %{}} id="tidying" class="label">
            <span class="loading loading-spinner loading-xs"></span>
            {gettext("Tidying your list…")}
          </p>
          <%!-- Pasting is how a list starts; once there are rows the hint is noise --%>
          <p :if={@pasted == %{} and ingredient_forms(@form) == []} id="paste-hint" class="label">
            <.icon name="hero-clipboard-document-list-mini" class="size-4" />
            {gettext("Paste a recipe's ingredient list to add it all at once")}
          </p>
        </fieldset>

        <fieldset class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Notes")}</legend>
          <.input
            field={@form[:notes]}
            id="meal-notes"
            type="textarea"
            rows="4"
            placeholder={gettext("e.g. Kids like it with extra cheese; freezes well")}
            aria-label={gettext("Notes")}
            wrapper_class="min-w-0"
            class="textarea w-full"
          />
        </fieldset>

        <fieldset id="link-rows" phx-hook=".EnterMovesOn" class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Links")}</legend>
          <div
            :for={{link, i} <- Enum.with_index(links(@form))}
            id={"link-#{i}"}
            class="relative"
          >
            <.input
              id={"link-#{i}-url"}
              type="url"
              name={@form[:links].name <> "[]"}
              value={link}
              placeholder="https://"
              aria-label={gettext("Link")}
              autocomplete="off"
              enterkeyhint="next"
              data-row-input
              wrapper_class="min-w-0"
              class="input w-full pr-10"
            />
            <.remove_button
              :if={i < length(links(@form)) - 1}
              event="remove_link"
              index={i}
              class={inset_button_class()}
            />
          </div>
        </fieldset>

        <fieldset class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Files")}</legend>
          <ul
            :if={@files != [] or @uploads.files.entries != []}
            class="list rounded-box border border-base-300 bg-base-100"
          >
            <li :for={file <- @files} id={"file-#{file.id}"} class="list-row items-center py-1">
              <a
                href={~p"/files/#{file.id}"}
                target="_blank"
                class="list-col-grow link link-hover truncate"
              >
                {file.filename}
              </a>
              <.remove_button event="delete_file" id={file.id} />
            </li>
            <li
              :for={entry <- @uploads.files.entries}
              id={"upload-#{entry.ref}"}
              class="list-row items-center py-1"
            >
              <span class="list-col-grow truncate">{entry.client_name}</span>
              <span
                :for={err <- upload_errors(@uploads.files, entry)}
                class="badge badge-error badge-soft"
              >
                {upload_error(err)}
              </span>
              <.remove_button event="cancel_upload" ref={entry.ref} />
            </li>
          </ul>
          <.live_file_input upload={@uploads.files} class="file-input w-full" />
          <p class="label">{gettext("PDF or photo, up to 20 MB")}</p>
        </fieldset>

        <div
          :if={errors(@form) != []}
          id="meal-error"
          role="alert"
          class="alert alert-error alert-soft"
        >
          <.icon name="hero-exclamation-circle" class="size-5" />
          <div>
            <p :for={message <- errors(@form)}>{message}</p>
          </div>
        </div>
      </.form>

      <%!-- Outside the meal form: its fields aren't the meal's, and forms can't nest. --%>
      <div
        :if={@customizing}
        id="ingredient-look"
        class="modal modal-open modal-bottom sm:modal-middle"
        role="dialog"
        aria-modal="true"
        aria-labelledby="ingredient-look-title"
        phx-window-keydown="close_look"
        phx-key="Escape"
      >
        <.focus_wrap id="ingredient-look-box" class="modal-box flex max-h-[80vh] flex-col gap-3">
          <div>
            <h2 id="ingredient-look-title" class="font-semibold">
              {gettext("%{name} in Bring!", name: @customizing.custom_name)}
            </h2>
            <p class="text-sm text-base-content/60">
              {gettext("Set on each Bring! list it's sent to.")}
            </p>
          </div>
          <form id="look-form" phx-change="look_change" phx-submit="look_change">
            <.input
              type="select"
              id="look-section"
              name="section"
              label={gettext("Category")}
              value={@customizing.section_key}
              options={for section <- @sections, do: {section.name, section.key}}
              prompt={gettext("Other (Bring!'s default)")}
              class="select w-full"
            />
            <.input
              type="search"
              id="look-icon-search"
              name="q"
              label={gettext("Icon")}
              value={@icon_query}
              placeholder={gettext("Borrow an item's icon, e.g. ginger")}
              autocomplete="off"
              phx-debounce="150"
              class="input w-full"
            />
          </form>
          <p :if={@customizing.icon_key} id="look-icon" class="flex items-center gap-2 text-sm">
            <.icon name="hero-swatch-mini" class="size-4 text-primary" />
            {gettext("Icon of %{name}", name: catalog_name(@catalog, @customizing.icon_key))}
            <button type="button" phx-click="pick_icon" phx-value-key="" class="btn btn-ghost btn-xs">
              {gettext("Clear")}
            </button>
          </p>
          <ul
            :if={@icons != []}
            id="look-icons"
            class="menu w-full overflow-y-auto rounded-box border border-base-300 p-1"
          >
            <li :for={item <- @icons}>
              <button
                type="button"
                id={"look-icon-#{item.key}"}
                phx-click="pick_icon"
                phx-value-key={item.key}
                aria-pressed={to_string(item.key == @customizing.icon_key)}
                class="flex justify-between"
              >
                {item.name}
                <.icon
                  :if={item.key == @customizing.icon_key}
                  name="hero-check-mini"
                  class="size-4 text-primary"
                />
              </button>
            </li>
          </ul>
          <div class="modal-action mt-0">
            <.button id="look-done" variant="primary" phx-click="close_look">
              {gettext("Done")}
            </.button>
          </div>
        </.focus_wrap>
        <div class="modal-backdrop" phx-click="close_look"></div>
      </div>

      <script :type={Phoenix.LiveView.ColocatedHook} name=".IngredientEntry">
        // Enter adds the highlighted suggestion, or else what's typed, and moves to its
        // details; arrows move the highlight; Enter in details goes back to the add box.
        // Rows move by dragging their handle, or by arrow keys on it.
        import Sortable from "@/vendor/sortable"
        import {options, step, highlight} from "@/js/combobox"
        export default {
          mounted() {
            this.active = -1
            const box = () => this.el.querySelector("#new-ingredient")
            const add = (name, event = "add_ingredient") => {
              name = name.trim()
              if (!name) return
              // LiveView leaves a focused field's value alone, so clear it here.
              box().value = ""
              this.active = -1
              this.pushEvent(event, {name}, ({focus}) => {
                document.getElementById(focus)?.focus()
              })
            }
            const move = (from, to, then) => {
              const order = [...this.el.querySelectorAll("[data-row]")].map((_, i) => i)
              order.splice(to, 0, ...order.splice(from, 1))
              this.pushEvent("reorder", {order}, then)
            }
            Sortable.create(this.el.querySelector("#ingredient-list"), {
              handle: "[data-handle]",
              draggable: "[data-row]",
              animation: 150,
              // The rows stay where dropped; the server's render matches them by id.
              onEnd: ({oldIndex, newIndex}) => {
                if (oldIndex !== newIndex) move(oldIndex, newIndex)
              }
            })
            this.el.addEventListener("keydown", e => {
              if (e.target.matches("[data-handle]") && (e.key === "ArrowUp" || e.key === "ArrowDown")) {
                e.preventDefault()
                const rows = [...this.el.querySelectorAll("[data-row]")]
                const from = rows.indexOf(e.target.closest("[data-row]"))
                const to = from + (e.key === "ArrowUp" ? -1 : 1)
                if (to < 0 || to >= rows.length) return
                move(from, to, () => document.getElementById(`ingredient-${to}-handle`)?.focus())
                return
              }
              if (e.target.matches("[data-details]") && e.key === "Enter") {
                e.preventDefault()
                box().focus()
              }
              if (e.target.id !== "new-ingredient") return
              const opts = options(this)
              if (e.key === "ArrowDown" || e.key === "ArrowUp") {
                e.preventDefault()
                step(this, e.target, e.key)
              } else if (e.key === "Enter") {
                e.preventDefault()
                add(opts[this.active]?.dataset.suggestion ?? e.target.value)
              } else if (e.key === "Escape") {
                this.active = -1
                e.target.blur()
              }
            })
            // Keep focus in the box, so the menu stays open long enough to be clicked.
            this.el.addEventListener("mousedown", e => {
              if (e.target.closest("[data-suggestion], [data-add-heading]")) e.preventDefault()
            })
            this.el.addEventListener("click", e => {
              // A tap on the handle mustn't reach the label, which would focus the details.
              if (e.target.closest("[data-handle]")) e.preventDefault()
              const opt = e.target.closest("[data-suggestion]")
              if (opt) add(opt.dataset.suggestion)
              if (e.target.closest("[data-add-heading]")) add(box().value, "add_heading")
            })
            // More than one line pasted is a recipe's list: the server adds a row per line.
            this.el.addEventListener("paste", e => {
              const text = e.clipboardData?.getData("text") ?? ""
              if (e.target.id !== "new-ingredient" || !/\S[^\S\n]*\r?\n\s*\S/.test(text)) return
              e.preventDefault()
              box().value = ""
              this.active = -1
              this.pushEvent("paste_ingredients", {text}, ({focus}) => {
                document.getElementById(focus)?.focus()
              })
            })
            this.el.addEventListener("input", e => {
              if (e.target.id === "new-ingredient") this.active = -1
            })
          },
          updated() { highlight(this, this.el.querySelector("#new-ingredient")) }
        }
      </script>

      <script :type={Phoenix.LiveView.ColocatedHook} name=".EnterMovesOn">
        export default {
          mounted() {
            this.el.addEventListener("keydown", e => {
              if (e.key !== "Enter" || !e.target.matches("[data-row-input]")) return
              e.preventDefault()
              const inputs = [...this.el.querySelectorAll("[data-row-input]")]
              const next = inputs[inputs.indexOf(e.target) + 1]
              if (next) next.focus()
            })
          }
        }
      </script>
    </Layouts.app>
    """
  end

  # Sits inside the input's right end, so rows with a ✕ stay as wide as the rest.
  defp inset_button_class, do: "btn-sm absolute right-1 top-1"

  # Matches the section headings on the meal page, so a meal reads the same in both.
  defp legend_class, do: "fieldset-legend pt-0 text-sm font-medium text-base-content/60"

  attr :event, :string, required: true
  attr :index, :integer, default: nil
  attr :path, :string, default: nil
  attr :id, :string, default: nil
  attr :ref, :string, default: nil
  attr :class, :any, default: nil

  defp remove_button(assigns) do
    ~H"""
    <.button
      type="button"
      variant="ghost"
      class={["btn-square shrink-0 text-base-content/40 hover:text-error", @class]}
      phx-click={@event}
      phx-value-index={@index}
      phx-value-path={@path}
      phx-value-id={@id}
      phx-value-ref={@ref}
      aria-label={gettext("Remove")}
    >
      <.icon name="hero-x-mark-mini" class="size-4" />
    </.button>
    """
  end

  @impl true
  def handle_event("validate", %{"meal" => params} = all, socket) do
    socket
    |> assign(:query, all["new_ingredient"] || "")
    |> assign_form(AshPhoenix.Form.validate(socket.assigns.form, params, errors: false))
    |> then(&{:noreply, &1})
  end

  def handle_event("remove_row", %{"path" => path}, socket) do
    {:noreply, assign_form(socket, AshPhoenix.Form.remove_form(socket.assigns.form, path))}
  end

  # The same ingredient may appear twice, e.g. Spices for paprika and for cumin.
  def handle_event("add_ingredient", %{"name" => name}, socket) do
    form = socket.assigns.form

    case String.trim(name) do
      "" ->
        {:reply, %{}, socket}

      name ->
        rows = length(ingredient_forms(form))
        # "Onions" typed in Swedish becomes the row "Lök".
        name = known_name(name, socket.assigns.ingredient_names) || name

        form =
          AshPhoenix.Form.add_form(form, :meal_ingredients,
            params: %{"ingredient_name" => name},
            validate?: false
          )

        {:reply, %{focus: "ingredient-#{rows}-details"},
         socket |> assign(:query, "") |> assign_form(form)}
    end
  end

  # A recipe's list pasted whole: a row per line, its details split off.
  # With Claude, the rows come once it has dropped the recipe's notes; see handle_async.
  def handle_event("paste_ingredients", %{"text" => text}, socket) do
    socket = assign(socket, :query, "")

    if Claude.enabled?() do
      known = Enum.map(socket.assigns.ingredient_names, &elem(&1, 0))
      leave_off = socket.assigns.leave_off_names
      locale = socket.assigns.current_scope.locale
      bring = bring_choices(socket)

      # A name per paste, so a second paste doesn't cancel the first; the text is kept
      # until Claude answers, for the plain parser if it can't.
      ref = make_ref()

      socket
      |> update(:pasted, &Map.put(&1, ref, text))
      |> start_async({:tidy, ref}, fn ->
        Claude.tidy_ingredients(text, known, leave_off, locale, bring)
      end)
      |> then(&{:reply, %{focus: "new-ingredient"}, assign_form(&1, &1.assigns.form)})
    else
      form = add_rows(socket, IngredientLine.parse_all(text))
      {:reply, %{focus: "new-ingredient"}, assign_form(socket, form)}
    end
  end

  def handle_event("suggest_ingredients", _params, socket) do
    title = socket.assigns.form[:title].value
    known = Enum.map(socket.assigns.ingredient_names, &elem(&1, 0))
    leave_off = socket.assigns.leave_off_names
    %{locale: locale} = socket.assigns.current_scope
    servings = household_servings(socket.assigns.current_scope)
    bring = bring_choices(socket)

    socket
    |> assign(:suggesting, true)
    |> start_async(:suggest, fn ->
      Claude.suggest_ingredients(title, known, leave_off, locale, servings, bring)
    end)
    |> then(&{:noreply, &1})
  end

  def handle_event("add_heading", %{"name" => name}, socket) do
    form =
      AshPhoenix.Form.add_form(socket.assigns.form, :meal_ingredients,
        params: %{"heading" => String.trim(name)},
        validate?: false
      )

    {:reply, %{focus: "new-ingredient"}, socket |> assign(:query, "") |> assign_form(form)}
  end

  def handle_event("reorder", %{"order" => order}, socket) do
    form = AshPhoenix.Form.sort_forms(socket.assigns.form, [:meal_ingredients], order)
    {:reply, %{}, assign_form(socket, form)}
  end

  # Within each heading's rows, Bring!'s section order; custom ingredients (nil sorts after
  # integers) last. Stable, so rows in one section keep the recipe's order.
  def handle_event("sort_by_section", _params, socket) do
    positions = socket.assigns.section_positions

    {keyed, _block} =
      socket.assigns.form
      |> ingredient_forms()
      |> Enum.with_index()
      |> Enum.map_reduce(0, fn {row, i}, block ->
        case AshPhoenix.Form.value(row, :ingredient_name) do
          name when name in [nil, ""] ->
            {{{block + 1, 0, nil}, i}, block + 1}

          name ->
            {{{block, 1, positions[String.downcase(String.trim(name))]}, i}, block}
        end
      end)

    order = keyed |> Enum.sort_by(&elem(&1, 0)) |> Enum.map(&elem(&1, 1))
    form = AshPhoenix.Form.sort_forms(socket.assigns.form, [:meal_ingredients], order)
    {:noreply, assign_form(socket, form)}
  end

  def handle_event("rename_row", %{"path" => path, "name" => name}, socket) do
    form =
      AshPhoenix.Form.update_form(socket.assigns.form, path, fn row ->
        AshPhoenix.Form.update_params(row, &Map.put(&1, "ingredient_name", name))
      end)

    {:noreply, assign_form(socket, form)}
  end

  # Marking creates a custom ingredient for a new name, as saving the meal would.
  def handle_event("toggle_leave_off", %{"name" => name}, socket) do
    scope = socket.assigns.current_scope

    if leave_off?(name, socket.assigns.leave_off_names),
      do:
        Kitchen.set_leave_off!(Kitchen.find_ingredient_by_name!(name, scope: scope), false,
          scope: scope
        ),
      else: Kitchen.mark_leave_off!(name, scope: scope)

    {:noreply, socket |> assign_ingredient_names(scope) |> assign_form(socket.assigns.form)}
  end

  # Opening creates a custom ingredient for a new name, as marking it had at home does.
  def handle_event("customize", %{"name" => name}, socket) do
    ingredient = Ingredient.named!(name, scope: socket.assigns.current_scope)

    {:noreply,
     socket |> assign(:customizing, ingredient) |> assign(:icon_query, "") |> assign(:icons, [])}
  end

  def handle_event("look_change", %{"section" => section} = params, socket) do
    socket =
      if blank_nil(section) == socket.assigns.customizing.section_key,
        do: socket,
        else:
          customize(socket, icon_key: socket.assigns.customizing.icon_key, section_key: section)

    q = params["q"] || ""

    {:noreply,
     socket |> assign(:icon_query, q) |> assign(:icons, icon_matches(q, socket.assigns.catalog))}
  end

  def handle_event("pick_icon", %{"key" => key}, socket) do
    {:noreply,
     customize(socket, icon_key: key, section_key: socket.assigns.customizing.section_key)}
  end

  def handle_event("close_look", _params, socket),
    do: {:noreply, assign(socket, :customizing, nil)}

  def handle_event("remove_link", %{"index" => i}, socket) do
    links = List.delete_at(links(socket.assigns.form), String.to_integer(i))
    form = AshPhoenix.Form.update_params(socket.assigns.form, &Map.put(&1, "links", links))
    {:noreply, assign_form(socket, form)}
  end

  def handle_event("cancel_upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :files, ref)}
  end

  def handle_event("delete_file", %{"id" => id}, socket) do
    {[file], files} = Enum.split_with(socket.assigns.files, &(&1.id == id))
    Kitchen.destroy_meal_file!(file, scope: socket.assigns.current_scope)
    {:noreply, assign(socket, :files, files)}
  end

  def handle_event("save", %{"meal" => params} = all, socket) do
    # A name typed in the add box but not yet added still counts.
    params =
      case String.trim(all["new_ingredient"] || "") do
        "" ->
          params

        name ->
          Map.update(
            params,
            "meal_ingredients",
            %{"0" => %{"ingredient_name" => name}},
            fn rows ->
              Map.put(rows, "#{map_size(rows)}", %{"ingredient_name" => name})
            end
          )
      end

    case save(socket, params) do
      {:ok, {:invalid, form}} ->
        {:noreply, assign_form(socket, form)}

      {:ok, meal} ->
        {:noreply, push_navigate(socket, to: ~p"/meals/#{meal}")}
    end
  end

  # One transaction, so the nutrition estimate the save starts sees the new PDFs.
  # A form that won't submit wrote nothing, so it comes back as a value, not a rollback.
  defp save(socket, params) do
    Ash.transact([Kitchen.Meal, MealFile], fn ->
      case AshPhoenix.Form.submit(socket.assigns.form, params: params) do
        {:ok, meal} ->
          consume_uploaded_entries(socket, :files, &add_file(&1, &2, meal, socket))
          meal

        {:error, form} ->
          {:invalid, form}
      end
    end)
  end

  defp add_file(%{path: path}, entry, meal, socket) do
    {:ok,
     Kitchen.add_meal_file!(meal.id, entry.client_name, File.read!(path),
       scope: socket.assigns.current_scope
     )}
  end

  @impl true
  def handle_async(:suggest, {:ok, {:ok, rows}}, socket) do
    socket = apply_looks(socket, rows)
    {:noreply, socket |> assign(:suggesting, false) |> assign_form(add_rows(socket, rows))}
  end

  def handle_async(:suggest, _failed, socket) do
    socket
    |> assign(:suggesting, false)
    |> put_flash(:error, gettext("Couldn't suggest ingredients, try again"))
    |> then(&{:noreply, &1})
  end

  def handle_async({:tidy, ref}, result, socket) do
    {text, pasted} = Map.pop(socket.assigns.pasted, ref)

    rows =
      case result do
        {:ok, {:ok, [_ | _] = rows}} -> rows
        _failed -> IngredientLine.parse_all(text)
      end

    socket = apply_looks(socket, rows)
    {:noreply, socket |> assign(:pasted, pasted) |> assign_form(add_rows(socket, rows))}
  end

  defp bring_choices(socket) do
    %{
      catalog: Enum.map(socket.assigns.catalog, & &1.name),
      categories: Enum.map(socket.assigns.sections, & &1.name)
    }
  end

  # Claude's category and icon for each new name, saved on a custom ingredient made for it, as
  # choosing them by hand would. Names already known keep their look, and so does a choice
  # Claude made up: only Bring!'s own categories and catalog items count.
  defp apply_looks(socket, rows) do
    %{current_scope: scope, ingredient_names: names, catalog: catalog, sections: sections} =
      socket.assigns

    looks =
      for {_details, name, look} <- rows,
          !known_name(name, names),
          icon = look.icon && catalog_key(catalog, look.icon),
          section = look.category && section_key(sections, look.category),
          icon || section,
          do: {name, icon, section}

    for {name, icon, section} <- looks, do: save_look(name, icon, section, scope)
    if looks == [], do: socket, else: assign_ingredient_names(socket, scope)
  end

  defp save_look(name, icon, section, scope) do
    ingredient = Ingredient.named!(name, scope: scope)

    if ingredient.key == nil and !ingredient.icon_key and !ingredient.section_key,
      do: Kitchen.customize_ingredient!(ingredient, icon, section, scope: scope)
  end

  defp section_key(sections, name), do: Enum.find_value(sections, &(&1.name == name && &1.key))

  defp catalog_key(catalog, name) do
    name = String.downcase(String.trim(name))
    Enum.find_value(catalog, &(name in &1.aliases && &1.key))
  end

  # `{details, name}` rows after the form's own, names matched like typed ones.
  defp add_rows(socket, rows) do
    names = socket.assigns.ingredient_names

    Enum.reduce(rows, socket.assigns.form, fn row, form ->
      {details, name} = {elem(row, 0), elem(row, 1)}

      AshPhoenix.Form.add_form(form, :meal_ingredients,
        params: %{"ingredient_name" => known_name(name, names) || name, "details" => details},
        validate?: false
      )
    end)
  end

  defp suggestable?(form),
    do: String.trim(form[:title].value || "") != "" and ingredient_forms(form) == []

  defp household_servings(scope),
    do: DinnerPlans.Accounts.get_household!(scope.household_id).servings

  defp assign_form(socket, form), do: socket |> assign(:form, to_form(form)) |> assign_matches()

  # Known ingredients matching what's typed in the add box.
  defp assign_matches(socket) do
    query = socket.assigns[:query] || ""
    assign(socket, :matches, Ingredient.matches(query, socket.assigns.ingredient_names))
  end

  defp ingredient_forms(%Phoenix.HTML.Form{source: form}), do: ingredient_forms(form)
  defp ingredient_forms(form), do: form.forms[:meal_ingredients] || []

  # The typed links, or the meal's before any typing; always ending in an empty one.
  defp links(form) do
    links = form.source.params["links"] || AshPhoenix.Form.value(form, :links) || []
    if links != [] and String.trim(List.last(links)) == "", do: links, else: links ++ [""]
  end

  # Every row's errors too; the title shows its own under the field.
  defp errors(form) do
    for {path, errors} <- AshPhoenix.Form.errors(form, format: :simple, for_path: :all),
        {field, message} <- errors,
        {path, field} != {[], :title},
        do: message
  end

  defp customize(socket, icon_key: icon, section_key: section) do
    scope = socket.assigns.current_scope

    ingredient =
      Kitchen.customize_ingredient!(
        socket.assigns.customizing,
        blank_nil(icon),
        blank_nil(section),
        load: :section_name,
        scope: scope
      )

    socket |> assign(:customizing, ingredient) |> assign_ingredient_names(scope)
  end

  defp blank_nil(""), do: nil
  defp blank_nil(value), do: value

  defp catalog_name(catalog, key),
    do: Enum.find_value(catalog, key, &(&1.key == key && &1.name))

  # Catalog items whose name in any language contains the query, the ones starting with it first.
  defp icon_matches(query, catalog) do
    names = Ingredient.matches(query, Enum.map(catalog, &{&1.name, &1.aliases}))
    Enum.flat_map(names, fn name -> Enum.filter(catalog, &(&1.name == name)) end)
  end

  # Every Bring! catalog name too, lowercased, to tell custom ingredients apart.
  defp assign_ingredient_names(socket, scope) do
    ingredients = Kitchen.list_ingredients!(load: [:name, :section_name], scope: scope)
    catalog_items = Enum.filter(ingredients, & &1.key)

    socket
    |> assign(:ingredient_names, Ingredient.aliases(ingredients))
    |> assign(:leave_off_names, for(%{leave_off: true} = i <- ingredients, do: i.name))
    |> assign(:sections, Ingredient.sections(ingredients))
    |> assign(
      :catalog,
      for(
        {item, {name, aliases}} <- Enum.zip(catalog_items, Ingredient.aliases(catalog_items)),
        do: %{key: item.key, name: name, aliases: aliases}
      )
    )
    # A customized custom ingredient's chosen section, by lowercased name, for its badge.
    |> assign(
      :looks,
      for(
        %{key: nil} = i <- ingredients,
        i.icon_key || i.section_key,
        into: %{},
        do: {String.downcase(i.name), %{section_name: i.section_name}}
      )
    )
    |> assign(
      :section_positions,
      for(
        {ingredient, {_name, aliases}} <- Enum.zip(ingredients, Ingredient.aliases(ingredients)),
        name <- aliases,
        into: %{},
        do: {name, ingredient.section_position}
      )
    )
    |> assign(
      :catalog_names,
      for(
        %{key: key, names: names} when key != nil <- ingredients,
        name <- Map.values(names),
        into: MapSet.new(),
        do: String.downcase(name)
      )
    )
  end

  defp known_name(typed, names) do
    typed = String.downcase(String.trim(typed || ""))
    Enum.find_value(names, fn {name, aliases} -> if typed in aliases, do: name end)
  end

  defp leave_off?(name, leave_off_names) do
    name = String.downcase(String.trim(name || ""))
    Enum.any?(leave_off_names, &(String.downcase(&1) == name))
  end

  # A heading row ("Sauce") names no ingredient.
  defp heading?(row), do: row[:ingredient_name].value in [nil, ""]

  # Not a Bring! catalog item, saved or not: it won't change language or get Bring!'s icon.
  defp custom?(name, catalog_names),
    do: String.downcase(String.trim(name || "")) not in catalog_names

  # The closest existing name to a new one, likely a typo or duplicate. 0.9 flags
  # "Cayene pepper" but not "Garlic powder" next to "Garlic".
  defp suggestion(typed, names) do
    typed = String.downcase(String.trim(typed || ""))

    {score, name} =
      for(
        {name, aliases} <- names,
        alias <- aliases,
        do: {String.jaro_distance(typed, alias), name}
      )
      |> Enum.max(fn -> {0, nil} end)

    # 1.0 is an exact match: an existing ingredient, nothing to suggest.
    if typed != "" and score >= 0.9 and score < 1.0, do: name
  end

  defp upload_error(:too_large), do: gettext("Over 20 MB")
  defp upload_error(:not_accepted), do: gettext("Only PDF, JPG, PNG or HEIC")
  defp upload_error(:too_many_files), do: gettext("Too many files")
  defp upload_error(_), do: gettext("Upload failed")
end
