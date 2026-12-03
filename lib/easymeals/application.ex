defmodule Easymeals.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      EasymealsWeb.Telemetry,
      Easymeals.Repo,
      {Oban,
       AshOban.config(
         Application.fetch_env!(:easymeals, :ash_domains),
         Application.fetch_env!(:easymeals, Oban)
       )},
      # Start a worker by calling: Easymeals.Worker.start_link(arg)
      # {Easymeals.Worker, arg},
      # Start to serve requests, typically the last entry
      {DNSCluster, query: Application.get_env(:easymeals, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Easymeals.PubSub},
      EasymealsWeb.Endpoint,
      {Task, &sync_bring/0}
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Easymeals.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp sync_bring do
    if Application.get_env(:easymeals, :sync_bring_on_start, true) do
      with {:error, error} <- Easymeals.Kitchen.sync_bring() do
        require Logger
        Logger.warning("Bring! sync at start failed: #{Exception.message(error)}")
      end
    end
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    EasymealsWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
