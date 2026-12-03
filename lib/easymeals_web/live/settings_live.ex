defmodule EasymealsWeb.SettingsLive do
  use EasymealsWeb, :live_view

  alias Easymeals.Kitchen

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket |> assign(:page_title, gettext("Settings")) |> load_lists()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <section class="space-y-4">
        <div class="flex items-center justify-between gap-4">
          <div>
            <h1 class="text-2xl font-semibold tracking-tight">{gettext("Settings")}</h1>
            <p class="text-sm text-base-content/60">
              {gettext("Each Bring! list is a shop. New ingredients go to the default list.")}
            </p>
          </div>
          <button
            id="sync-now"
            phx-click="sync"
            phx-disable-with={gettext("Syncing…")}
            class="shrink-0 rounded-full bg-base-content px-4 py-2 text-sm font-medium text-base-100 transition hover:opacity-85 active:scale-95"
          >
            {gettext("Sync now")}
          </button>
        </div>

        <form
          id="default-list-form"
          phx-change="make_default"
          class="divide-y divide-base-300 overflow-hidden rounded-2xl border border-base-300"
        >
          <label
            :for={list <- @lists}
            id={"list-#{list.uuid}"}
            class="flex cursor-pointer items-center justify-between gap-3 px-4 py-3 transition hover:bg-base-200"
          >
            <span class="font-medium">{list.name}</span>
            <span class="flex items-center gap-2 text-sm text-base-content/60">
              <span :if={list.default}>{gettext("Default")}</span>
              <input
                type="radio"
                name="uuid"
                value={list.uuid}
                checked={list.default}
                class="size-5 accent-base-content"
              />
            </span>
          </label>
          <p
            :if={@lists == []}
            id="no-lists"
            class="px-4 py-6 text-center text-sm text-base-content/60"
          >
            {gettext("No Bring! lists yet. Press Sync now.")}
          </p>
        </form>
      </section>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("sync", _params, socket) do
    socket =
      case Kitchen.sync_bring() do
        :ok ->
          put_flash(socket, :info, gettext("Synced with Bring!"))

        {:error, error} ->
          put_flash(
            socket,
            :error,
            gettext("Sync failed: %{error}", error: sync_error(error))
          )
      end

    {:noreply, load_lists(socket)}
  end

  def handle_event("make_default", %{"uuid" => uuid}, socket) do
    Kitchen.BringList |> Ash.get!(uuid) |> Kitchen.make_default_list!()
    {:noreply, load_lists(socket)}
  end

  # Show the Bring! client's own message rather than Ash's wrapped report.
  defp sync_error(%{errors: [%{error: message} | _]}) when is_binary(message), do: message
  defp sync_error(error), do: Exception.message(error)

  defp load_lists(socket) do
    assign(socket, :lists, Kitchen.list_bring_lists!(query: [sort: :name]))
  end
end
