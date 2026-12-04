defmodule DinnerPlans.AccountsTest do
  use DinnerPlans.DataCase, async: true

  alias DinnerPlans.Accounts

  test "a stored token that no longer decrypts reads as signed out" do
    account = account_fixture()

    # As after the secret key changes.
    DinnerPlans.Repo.query!("UPDATE accounts SET refresh_token = 'garbage' WHERE id = $1", [
      Ecto.UUID.dump!(account.id)
    ])

    assert Accounts.bring_session(account.id) == {:error, "Bring! signed you out; sign in again"}
    # Signed out for good, so they're asked to sign in again.
    refute Accounts.get_signed_in_account!(account.id)
  end
end
