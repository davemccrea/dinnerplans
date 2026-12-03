defmodule DinnerPlans.Accounts.EncryptedString do
  @moduledoc """
  A string stored encrypted with the endpoint's `SECRET_KEY_BASE`. A value that no
  longer decrypts (the key changed) reads as nil, which signs its account out.
  """
  use Ash.Type

  # Old app name: changing the salt would make saved Bring! sign-ins unreadable.
  @salt "easymeals encrypted string"

  @impl true
  def storage_type(_), do: :text

  @impl true
  def cast_input(value, _) when is_binary(value) or is_nil(value), do: {:ok, value}
  def cast_input(_, _), do: :error

  @impl true
  def cast_stored(nil, _), do: {:ok, nil}

  def cast_stored(value, _) when is_binary(value) do
    case Plug.Crypto.decrypt(secret(), @salt, value, max_age: :infinity) do
      {:ok, plain} -> {:ok, plain}
      {:error, _} -> {:ok, nil}
    end
  end

  def cast_stored(_, _), do: :error

  @impl true
  def dump_to_native(nil, _), do: {:ok, nil}

  def dump_to_native(value, _) when is_binary(value),
    do: {:ok, Plug.Crypto.encrypt(secret(), @salt, value)}

  def dump_to_native(_, _), do: :error

  defp secret,
    do: Application.fetch_env!(:dinner_plans, DinnerPlansWeb.Endpoint)[:secret_key_base]
end
