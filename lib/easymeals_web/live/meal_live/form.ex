defmodule EasymealsWeb.MealLive.Form do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.MealFile

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     socket
     |> load(params)
     |> assign(:ingredient_names, ingredient_names())
     |> allow_upload(:files,
       accept: Map.keys(MealFile.types()),
       max_entries: 10,
       max_file_size: 20_000_000
     )}
  end

  defp load(socket, %{"id" => id}) do
    meal = Kitchen.get_meal!(id, load: [meal_ingredients: :ingredient_name, files: []])

    socket
    |> assign(:page_title, gettext("Edit meal"))
    |> assign(:meal, meal)
    |> assign(:files, meal.files)
    |> assign_form(Kitchen.form_to_update_meal(meal, as: "meal"))
  end

  defp load(socket, _params) do
    socket
    |> assign(:page_title, gettext("New meal"))
    |> assign(:meal, nil)
    |> assign(:files, [])
    |> assign_form(Kitchen.form_to_create_meal(as: "meal"))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="text-2xl font-semibold tracking-tight">{@page_title}</h1>

      <.form for={@form} id="meal-form" phx-change="validate" phx-submit="save" class="space-y-6">
        <input
          id="meal-title"
          name={@form[:title].name}
          value={@form[:title].value}
          placeholder={gettext("Title, e.g. Spaghetti bolognese")}
          autocomplete="off"
          required
          class="w-full rounded-2xl border border-base-300 bg-base-100 px-4 py-3 text-lg font-medium outline-none transition focus:border-base-content/40"
        />

        <section>
          <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Ingredients")}</h2>
          <div
            id="ingredient-rows"
            phx-hook=".EnterMovesOn"
            class="divide-y divide-base-300 rounded-2xl border border-base-300"
          >
            <.inputs_for :let={row} field={@form[:meal_ingredients]}>
              <div id={"ingredient-#{row.index}"} class="flex items-center">
                <input
                  id={"ingredient-#{row.index}-name"}
                  name={row[:ingredient_name].name}
                  value={row[:ingredient_name].value}
                  list="ingredient-names"
                  placeholder={gettext("Ingredient")}
                  autocomplete="off"
                  data-row-input
                  class={[row_input(), "min-w-0 flex-1"]}
                />
                <input
                  id={"ingredient-#{row.index}-amount"}
                  name={row[:amount].name}
                  value={row[:amount].value}
                  placeholder={gettext("Amount")}
                  autocomplete="off"
                  data-row-input
                  class={[row_input(), "w-28 text-right text-base-content/70"]}
                />
                <.remove_button :if={!last_row?(@form, row)} event="remove_row" path={row.name} />
                <span :if={last_row?(@form, row)} class="w-10" />
              </div>
            </.inputs_for>
          </div>
          <datalist id="ingredient-names">
            <option :for={name <- @ingredient_names} value={name} />
          </datalist>
        </section>

        <section>
          <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Links")}</h2>
          <div
            id="link-rows"
            phx-hook=".EnterMovesOn"
            class="divide-y divide-base-300 rounded-2xl border border-base-300"
          >
            <div
              :for={{link, i} <- Enum.with_index(links(@form))}
              id={"link-#{i}"}
              class="flex items-center"
            >
              <input
                id={"link-#{i}-url"}
                type="url"
                name={@form[:links].name <> "[]"}
                value={link}
                placeholder="https://"
                autocomplete="off"
                data-row-input
                class={[row_input(), "min-w-0 flex-1"]}
              />
              <.remove_button :if={i < length(links(@form)) - 1} event="remove_link" index={i} />
            </div>
          </div>
        </section>

        <section>
          <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Files")}</h2>
          <div class="space-y-2">
            <div
              :for={file <- @files}
              id={"file-#{file.id}"}
              class="flex items-center justify-between rounded-xl border border-base-300 px-4 py-2 text-sm"
            >
              <a href={~p"/files/#{file.id}"} target="_blank" class="truncate hover:underline">
                {file.filename}
              </a>
              <.remove_button event="delete_file" id={file.id} />
            </div>
            <div
              :for={entry <- @uploads.files.entries}
              id={"upload-#{entry.ref}"}
              class="flex items-center justify-between rounded-xl border border-dashed border-base-300 px-4 py-2 text-sm"
            >
              <span class="truncate">{entry.client_name}</span>
              <span :for={err <- upload_errors(@uploads.files, entry)} class="text-error">
                {upload_error(err)}
              </span>
              <.remove_button event="cancel_upload" ref={entry.ref} />
            </div>
            <label class="flex cursor-pointer items-center justify-center gap-2 rounded-xl border border-dashed border-base-300 px-4 py-3 text-sm text-base-content/60 transition hover:bg-base-200">
              <.icon name="hero-arrow-up-tray-mini" class="size-4" />
              {gettext("Add PDF or photo (up to 20 MB)")}
              <.live_file_input upload={@uploads.files} class="sr-only" />
            </label>
          </div>
        </section>

        <div
          :if={errors(@form) != []}
          id="meal-error"
          class="rounded-xl bg-error/10 px-4 py-3 text-sm text-error"
        >
          <p :for={message <- errors(@form)}>{message}</p>
        </div>

        <div class="flex justify-end gap-2">
          <.link
            navigate={if @meal, do: ~p"/meals/#{@meal}", else: ~p"/meals"}
            class="rounded-full px-4 py-2 text-sm font-medium transition hover:bg-base-200"
          >
            {gettext("Cancel")}
          </.link>
          <button
            id="save-meal"
            phx-disable-with={gettext("Saving…")}
            class="rounded-full bg-base-content px-5 py-2 text-sm font-medium text-base-100 transition hover:opacity-85 active:scale-95"
          >
            {gettext("Save")}
          </button>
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

  attr :event, :string, required: true
  attr :index, :integer, default: nil
  attr :path, :string, default: nil
  attr :id, :string, default: nil
  attr :ref, :string, default: nil

  defp remove_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click={@event}
      phx-value-index={@index}
      phx-value-path={@path}
      phx-value-id={@id}
      phx-value-ref={@ref}
      aria-label={gettext("Remove")}
      class="grid size-10 shrink-0 place-items-center text-base-content/40 transition hover:text-error"
    >
      <.icon name="hero-x-mark-mini" class="size-4" />
    </button>
    """
  end

  defp row_input,
    do:
      "bg-transparent px-4 py-3 outline-none placeholder:text-base-content/35 focus:bg-base-200/60"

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
    Kitchen.destroy_meal_file!(file)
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
          {:ok, Kitchen.add_meal_file!(meal.id, entry.client_name, File.read!(path))}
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

  defp ingredient_names do
    Kitchen.list_ingredients!(load: :name, query: [sort: :name])
    |> Enum.map(& &1.name)
    |> Enum.uniq()
  end

  defp upload_error(:too_large), do: gettext("Over 20 MB")
  defp upload_error(:not_accepted), do: gettext("Only PDF, JPG, PNG or HEIC")
  defp upload_error(:too_many_files), do: gettext("Too many files")
  defp upload_error(_), do: gettext("Upload failed")
end
