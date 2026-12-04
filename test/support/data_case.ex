defmodule DinnerPlans.DataCase do
  @moduledoc """
  This module defines the setup for tests requiring
  access to the application's data layer.

  You may define functions here to be used as helpers in
  your tests.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use DinnerPlans.DataCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      alias DinnerPlans.Repo

      import Ecto
      import Ecto.Changeset
      import Ecto.Query
      import DinnerPlans.DataCase
    end
  end

  setup tags do
    DinnerPlans.DataCase.setup_sandbox(tags)
    :ok
  end

  @doc """
  Sets up the sandbox based on the test tags.
  """
  def setup_sandbox(tags) do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(DinnerPlans.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)
  end

  @doc "An account whose Bring! refresh token `BringStub` accepts, in a household of its own unless `attrs` names one."
  def account_fixture(attrs \\ %{}) do
    DinnerPlans.Accounts.upsert_account!(
      Map.merge(
        %{
          bring_uuid: "user-1",
          email: "family@example.com",
          refresh_token: "refresh",
          household_id: attrs[:household_id] || DinnerPlans.Accounts.create_household!().id
        },
        attrs
      )
    )
  end

  @doc """
  A helper that transforms changeset errors into a map of messages.

      assert {:error, changeset} = Accounts.create_user(%{password: "short"})
      assert "password is too short" in errors_on(changeset).password
      assert %{password: ["password is too short"]} = errors_on(changeset)

  """
  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
