defmodule DinnerPlansWeb.ConnCase do
  @moduledoc """
  This module defines the test case to be used by
  tests that require setting up a connection.

  Such tests rely on `Phoenix.ConnTest` and also
  import other functionality to make it easier
  to build common data structures and query the data layer.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use DinnerPlansWeb.ConnCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      # The default endpoint for testing
      @endpoint DinnerPlansWeb.Endpoint

      use DinnerPlansWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import DinnerPlansWeb.ConnCase
      import DinnerPlans.DataCase, only: [account_fixture: 0, account_fixture: 1]
    end
  end

  @doc "Setup that signs `conn` in to a new account: `setup :sign_in`."
  def sign_in(%{conn: conn}) do
    account = DinnerPlans.DataCase.account_fixture()
    %{conn: sign_in(conn, account), account: account}
  end

  def sign_in(conn, account), do: Plug.Test.init_test_session(conn, account_id: account.id)

  setup tags do
    DinnerPlans.DataCase.setup_sandbox(tags)
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end
end
