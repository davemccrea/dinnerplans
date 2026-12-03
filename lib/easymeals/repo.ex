defmodule Easymeals.Repo do
  use Ecto.Repo,
    otp_app: :easymeals,
    adapter: Ecto.Adapters.Postgres
end
