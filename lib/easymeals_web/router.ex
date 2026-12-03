defmodule EasymealsWeb.Router do
  use EasymealsWeb, :router

  import EasymealsWeb.AccountAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {EasymealsWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", EasymealsWeb do
    pipe_through :browser

    get "/sign-in", SessionController, :new
    post "/sign-in", SessionController, :create
    delete "/sign-out", SessionController, :delete
  end

  scope "/", EasymealsWeb do
    pipe_through [:browser, :require_account]

    live_session :signed_in, on_mount: {EasymealsWeb.AccountAuth, :require_account} do
      live "/", WeekLive
      live "/staples", StaplesLive
      live "/settings", SettingsLive
      live "/meals", MealLive.Index
      live "/meals/new", MealLive.Form
      live "/meals/:id", MealLive.Show
      live "/meals/:id/edit", MealLive.Form
    end

    get "/files/:id", MealFileController, :show
  end

  # Other scopes may use custom stacks.
  # scope "/api", EasymealsWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:easymeals, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: EasymealsWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
