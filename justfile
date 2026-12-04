set shell := ["bash", "-c"]
set dotenv-load

# Override with `PORT=4001 just dev` or `just port=4001 dev`
port := env("PORT", "4000")

[private]
default:
    @just --list --unsorted

# Run the development server
[group('development')]
dev:
    # Start IEx only with a terminal attached; it exits on EOF when run in the background.
    PORT={{ port }} $([ -t 0 ] && echo iex -S) mix phx.server

# Run the test suite (extra args go to mix test)
[group('development')]
test *args:
    mix test {{ args }}

# Format all Elixir files
[group('development')]
format:
    mix format

# Open the Backlog.md issue board in the browser (npm i -g backlog.md)
[group('development')]
open-issues:
    backlog browser

# Drop and set up the local dev and test databases
[group('development')]
reset-db:
    mix ecto.drop
    mix ecto.create
    mix ecto.migrate
    MIX_ENV=test mix ecto.drop
    MIX_ENV=test mix ecto.create
    MIX_ENV=test mix ecto.migrate

# Seed the local database
[group('development')]
seed-db:
    mix run priv/repo/seeds.exs

# Bump the version (patch, minor or major; asks if not given), tag, push and deploy
[group('deploy')]
release *bump:
    scripts/deploy.sh {{ bump }}

# Pull the latest code and rebuild and restart the app (run on the server)
[group('server')]
deploy:
    git pull --ff-only
    docker compose up -d --build
