import Config

config :dinner_plans, Oban, testing: :manual

config :ash,
  policies: [show_policy_breakdowns?: true],
  keyset_signing_secret: "HB7W9zVeDFYtTGK0er7QJcMadt+M5T/UmE1FJodDPrA",
  disable_async?: true

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :dinner_plans, DinnerPlans.Repo,
  username: "david",
  password: nil,
  hostname: "localhost",
  database: "easymeals_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :dinner_plans, DinnerPlansWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "2cpltSLMo7uxkyyNCuTO9cwNRwFkmjiOgOQnN60AUOoJjn9l5HJHIn/bu3w4vMaW",
  server: false

# In test we don't send emails
config :dinner_plans, DinnerPlans.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

config :dinner_plans, allowed_emails: ["family@example.com", "partner@example.com"]
config :dinner_plans, bring_req_options: [plug: {Req.Test, DinnerPlans.Bring.Client}]

config :dinner_plans,
  anthropic_api_key: "test",
  claude_req_options: [plug: {Req.Test, DinnerPlans.Claude}, retry: false]
