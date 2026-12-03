defmodule DinnerPlansWeb.MealLive.Form do
  use DinnerPlansWeb, :live_view

  alias DinnerPlans.Kitchen
  alias DinnerPlans.Kitchen.MealFile

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     socket
     |> load(params)
     |> assign(:ingredient_names, ingredient_names(socket.assigns.current_scope))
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
    |> assign(:page_title, gettext("Edit meal"))
    |> assign(:meal, meal)
    |> assign(:files, meal.files)
    |> assign_form(
      Kitchen.form_to_update_meal(meal, as: "meal", scope: socket.assigns.current_scope)
    )
  end

  # A title can come from the week's meal search: "Add “Lasagne” as a new meal".
  defp load(socket, params) do
    socket
    |> assign(:page_title, gettext("New meal"))
    |> assign(:meal, nil)
    |> assign(:files, [])
    |> assign_form(
      Kitchen.form_to_create_meal(
        as: "meal",
        params: Map.take(params, ["title"]),
        scope: socket.assigns.current_scope
      )
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:meals}>
      <div class="flex items-center justify-between gap-4">
        <h1 class="text-2xl font-semibold tracking-tight">{@page_title}</h1>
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
            phx-disable-with={gettext("Saving…")}
          >
            {gettext("Save")}
          </.button>
        </div>
      </div>

      <.form for={@form} id="meal-form" phx-change="validate" phx-submit="save" class="space-y-4">
        <fieldset class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Title")}</legend>
          <div class="flex items-center gap-2">
            <.input
              field={@form[:title]}
              id="meal-title"
              placeholder={gettext("e.g. Spaghetti bolognese")}
              autocomplete="off"
              required
              wrapper_class="min-w-0 flex-1"
              class="input w-full"
            />
          </div>
        </fieldset>

        <fieldset id="ingredient-rows" phx-hook=".EnterMovesOn" class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Ingredients")}</legend>
          <.inputs_for :let={row} field={@form[:meal_ingredients]}>
            <div id={"ingredient-#{row.index}"} class="max-sm:pb-2">
              <%!-- Phones stack name over details, joined into one block so each ingredient reads as one --%>
              <div class="grid sm:grid-cols-2 sm:gap-2">
                <.input
                  field={row[:ingredient_name]}
                  id={"ingredient-#{row.index}-name"}
                  list="ingredient-names"
                  placeholder={gettext("Ingredient")}
                  aria-label={gettext("Ingredient")}
                  autocomplete="off"
                  enterkeyhint="next"
                  data-row-input
                  wrapper_class="min-w-0"
                  class="input relative w-full max-sm:rounded-b-none focus:z-10"
                />
                <div class="relative min-w-0">
                  <.input
                    field={row[:amount]}
                    id={"ingredient-#{row.index}-amount"}
                    placeholder={gettext("Details, e.g. whole grain 200 g")}
                    aria-label={gettext("Details")}
                    autocomplete="off"
                    enterkeyhint="next"
                    data-row-input
                    wrapper_class="min-w-0"
                    class="input w-full pr-10 max-sm:-mt-px max-sm:rounded-t-none"
                  />
                  <.remove_button
                    :if={!last_row?(@form, row)}
                    event="remove_row"
                    path={row.name}
                    class={inset_button_class()}
                  />
                </div>
              </div>
            </div>
            <p
              :if={match = suggestion(row[:ingredient_name].value, @ingredient_names)}
              id={"ingredient-#{row.index}-suggestion"}
              class="label -mt-1 text-warning"
            >
              <.icon name="hero-light-bulb-mini" class="size-4" />
              {gettext("New ingredient. Did you mean %{name}?", name: match)}
            </p>
          </.inputs_for>
          <datalist id="ingredient-names">
            <option :for={name <- @ingredient_names} value={name} />
          </datalist>
        </fieldset>

        <fieldset class="fieldset gap-2">
          <legend class={legend_class()}>{gettext("Notes")}</legend>
          <div class="flex items-start gap-2">
            <.input
              field={@form[:notes]}
              id="meal-notes"
              type="textarea"
              rows="4"
              placeholder={gettext("e.g. Kids like it with extra cheese; freezes well")}
              aria-label={gettext("Notes")}
              wrapper_class="min-w-0 flex-1"
              class="textarea w-full"
            />
          </div>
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
            class="list rounded-box border border-base-300"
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
          <div class="flex items-center gap-2">
            <.live_file_input upload={@uploads.files} class="file-input min-w-0 flex-1" />
          </div>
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
  attr :class, :string, default: nil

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
  def handle_event("validate", %{"meal" => params}, socket) do
    {:noreply,
     assign_form(socket, AshPhoenix.Form.validate(socket.assigns.form, params, errors: false))}
  end

  def handle_event("remove_row", %{"path" => path}, socket) do
    {:noreply, assign_form(socket, AshPhoenix.Form.remove_form(socket.assigns.form, path))}
  end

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

  def handle_event("save", %{"meal" => params}, socket) do
    # Rows without a name, like the empty last row, aren't ingredients.
    params =
      Map.update(params, "meal_ingredients", %{}, fn rows ->
        Map.reject(rows, fn {_i, row} -> String.trim(row["ingredient_name"] || "") == "" end)
      end)

    case AshPhoenix.Form.submit(socket.assigns.form, params: params) do
      {:ok, meal} ->
        consume_uploaded_entries(socket, :files, fn %{path: path}, entry ->
          {:ok,
           Kitchen.add_meal_file!(meal.id, entry.client_name, File.read!(path),
             scope: socket.assigns.current_scope
           )}
        end)

        {:noreply, push_navigate(socket, to: ~p"/meals/#{meal}")}

      {:error, form} ->
        {:noreply, assign_form(socket, form)}
    end
  end

  # There is always an empty ingredient row at the end to type the next one into.
  defp assign_form(socket, form) do
    rows = ingredient_forms(form)

    form =
      if rows != [] and blank_row?(List.last(rows)),
        do: form,
        else: AshPhoenix.Form.add_form(form, :meal_ingredients, validate?: false)

    assign(socket, :form, to_form(form))
  end

  defp ingredient_forms(%Phoenix.HTML.Form{source: form}), do: ingredient_forms(form)
  defp ingredient_forms(form), do: form.forms[:meal_ingredients] || []

  defp blank_row?(row) do
    Enum.all?(
      [:ingredient_name, :amount],
      &(String.trim(AshPhoenix.Form.value(row, &1) || "") == "")
    )
  end

  defp last_row?(form, row), do: row.index == length(ingredient_forms(form)) - 1

  # The typed links, or the meal's before any typing; always ending in an empty one.
  defp links(form) do
    links = form.source.params["links"] || AshPhoenix.Form.value(form, :links) || []
    if links != [] and String.trim(List.last(links)) == "", do: links, else: links ++ [""]
  end

  defp errors(form), do: AshPhoenix.Form.errors(form, format: :plaintext)

  defp ingredient_names(scope) do
    Kitchen.list_ingredients!(load: :name, query: [sort: :name], scope: scope)
    |> Enum.map(& &1.name)
    |> Enum.uniq()
  end

  # The closest existing name to a new one, likely a typo or duplicate. 0.9 flags
  # "Cayene pepper" but not "Garlic powder" next to "Garlic".
  defp suggestion(typed, names) do
    typed = String.downcase(String.trim(typed || ""))

    {score, name} =
      names
      |> Enum.map(&{String.jaro_distance(typed, String.downcase(&1)), &1})
      |> Enum.max(fn -> {0, nil} end)

    # 1.0 is an exact match: an existing ingredient, nothing to suggest.
    if typed != "" and score >= 0.9 and score < 1.0, do: name
  end

  defp upload_error(:too_large), do: gettext("Over 20 MB")
  defp upload_error(:not_accepted), do: gettext("Only PDF, JPG, PNG or HEIC")
  defp upload_error(:too_many_files), do: gettext("Too many files")
  defp upload_error(_), do: gettext("Upload failed")
end
