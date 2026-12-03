defmodule EasymealsWeb.MealLive.Form do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen
  alias Easymeals.Kitchen.{Ingredient, MealFile}

  @empty_row %{"name" => "", "amount" => ""}

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     socket
     |> load(params)
     |> assign(:error, nil)
     |> assign(:ingredient_names, ingredient_names())
     |> allow_upload(:files,
       accept: MealFile.extensions(),
       max_entries: 10,
       max_file_size: 20_000_000
     )}
  end

  defp load(socket, %{"id" => id}) do
    meal = Kitchen.get_meal!(id, load: [meal_ingredients: :ingredient, files: []])

    rows =
      Enum.map(meal.meal_ingredients, fn row ->
        %{"name" => Ingredient.name(row.ingredient), "amount" => row.amount || ""}
      end)

    socket
    |> assign(:page_title, gettext("Edit meal"))
    |> assign(:meal, meal)
    |> assign(:title, meal.title)
    |> assign(:rows, with_empty_last(rows, @empty_row))
    |> assign(:links, with_empty_last(meal.links, ""))
  end

  defp load(socket, _params) do
    socket
    |> assign(:page_title, gettext("New meal"))
    |> assign(:meal, nil)
    |> assign(:title, "")
    |> assign(:rows, [@empty_row])
    |> assign(:links, [""])
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="text-2xl font-semibold tracking-tight">{@page_title}</h1>

      <form id="meal-form" phx-change="change" phx-submit="save" class="space-y-6">
        <input
          id="meal-title"
          name="meal[title]"
          value={@title}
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
            <div
              :for={{row, i} <- Enum.with_index(@rows)}
              id={"ingredient-#{i}"}
              class="flex items-center"
            >
              <input
                id={"ingredient-#{i}-name"}
                name={"meal[ingredients][#{i}][name]"}
                value={row["name"]}
                list="ingredient-names"
                placeholder={gettext("Ingredient")}
                autocomplete="off"
                data-row-input
                class={[row_input(), "min-w-0 flex-1"]}
              />
              <input
                id={"ingredient-#{i}-amount"}
                name={"meal[ingredients][#{i}][amount]"}
                value={row["amount"]}
                placeholder={gettext("Amount")}
                autocomplete="off"
                data-row-input
                class={[row_input(), "w-28 text-right text-base-content/70"]}
              />
              <.remove_button :if={i < length(@rows) - 1} event="remove_row" index={i} />
              <span :if={i == length(@rows) - 1} class="w-10" />
            </div>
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
              :for={{link, i} <- Enum.with_index(@links)}
              id={"link-#{i}"}
              class="flex items-center"
            >
              <input
                id={"link-#{i}-url"}
                type="url"
                name={"meal[links][#{i}]"}
                value={link}
                placeholder="https://"
                autocomplete="off"
                data-row-input
                class={[row_input(), "min-w-0 flex-1"]}
              />
              <.remove_button :if={i < length(@links) - 1} event="remove_link" index={i} />
            </div>
          </div>
        </section>

        <section>
          <h2 class="mb-2 text-sm font-medium text-base-content/60">{gettext("Files")}</h2>
          <div class="space-y-2">
            <div
              :for={file <- (@meal && @meal.files) || []}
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

        <p :if={@error} id="meal-error" class="rounded-xl bg-error/10 px-4 py-3 text-sm text-error">
          {@error}
        </p>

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
      </form>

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
  attr :id, :string, default: nil
  attr :ref, :string, default: nil

  defp remove_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click={@event}
      phx-value-index={@index}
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
  def handle_event("change", %{"meal" => params}, socket) do
    {:noreply,
     socket
     |> assign(:title, params["title"] || "")
     |> assign(:rows, with_empty_last(indexed(params["ingredients"]), @empty_row))
     |> assign(:links, with_empty_last(indexed(params["links"]), ""))}
  end

  def handle_event("remove_row", %{"index" => i}, socket) do
    {:noreply, update(socket, :rows, &List.delete_at(&1, String.to_integer(i)))}
  end

  def handle_event("remove_link", %{"index" => i}, socket) do
    {:noreply, update(socket, :links, &List.delete_at(&1, String.to_integer(i)))}
  end

  def handle_event("cancel_upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :files, ref)}
  end

  def handle_event("delete_file", %{"id" => id}, socket) do
    id |> Kitchen.get_meal_file!(query: [select: [:id]]) |> Kitchen.destroy_meal_file!()
    {:noreply, load(socket, %{"id" => socket.assigns.meal.id}) |> keep_unsaved(socket)}
  end

  def handle_event("save", %{"meal" => params}, socket) do
    attrs = %{
      title: params["title"],
      links: indexed(params["links"]),
      ingredients: indexed(params["ingredients"])
    }

    result =
      case socket.assigns.meal do
        nil -> Kitchen.create_meal(attrs)
        meal -> Kitchen.update_meal(meal, attrs)
      end

    case result do
      {:ok, meal} ->
        consume_uploaded_entries(socket, :files, fn %{path: path}, entry ->
          {:ok,
           Kitchen.add_meal_file!(%{
             meal_id: meal.id,
             filename: entry.client_name,
             content_type: MealFile.content_type(entry.client_name),
             data: File.read!(path)
           })}
        end)

        {:noreply, push_navigate(socket, to: ~p"/meals/#{meal}")}

      {:error, error} ->
        {:noreply, assign(socket, :error, error_message(error))}
    end
  end

  # Deleting a file reloads the meal; keep what was typed but not yet saved.
  defp keep_unsaved(reloaded, socket) do
    assign(reloaded, Map.take(socket.assigns, [:title, :rows, :links]))
  end

  # Form params come as %{"0" => _, "1" => _}; keep their order.
  defp indexed(nil), do: []

  defp indexed(map) do
    map |> Enum.sort_by(fn {i, _} -> String.to_integer(i) end) |> Enum.map(&elem(&1, 1))
  end

  defp with_empty_last(items, empty) do
    if items != [] and blank?(List.last(items)), do: items, else: items ++ [empty]
  end

  defp blank?(%{} = row), do: Enum.all?(row, fn {_, v} -> String.trim(v || "") == "" end)
  defp blank?(value), do: String.trim(value) == ""

  defp ingredient_names do
    Kitchen.list_ingredients!() |> Enum.map(&Ingredient.name/1) |> Enum.uniq() |> Enum.sort()
  end

  defp error_message(%{errors: errors}), do: Enum.map_join(errors, ". ", &Exception.message/1)

  defp upload_error(:too_large), do: gettext("Over 20 MB")
  defp upload_error(:not_accepted), do: gettext("Only PDF, JPG, PNG or HEIC")
  defp upload_error(:too_many_files), do: gettext("Too many files")
  defp upload_error(_), do: gettext("Upload failed")
end
