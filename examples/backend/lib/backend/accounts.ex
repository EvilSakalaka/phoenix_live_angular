defmodule Backend.Accounts do
  import Ecto.Query, warn: false

  alias Backend.Accounts.User
  alias Backend.Repo

  def get_user(id) when is_integer(id), do: Repo.get(User, id)
  def get_user(_id), do: nil

  def get_user_by_email(email) when is_binary(email) do
    Repo.get_by(User, email: normalize_email(email))
  end

  def get_user_by_email(_email), do: nil

  def register_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs)
    |> Repo.insert()
  end

  def authenticate_user(email, password) when is_binary(email) and is_binary(password) do
    user = get_user_by_email(email)

    if user && verify_password(password, user.password_hash) do
      {:ok, user}
    else
      {:error, :invalid_credentials}
    end
  end

  def authenticate_user(_email, _password) do
    {:error, :invalid_credentials}
  end

  def normalize_email(email), do: email |> String.trim() |> String.downcase()

  def hash_password(password) when is_binary(password) do
    iterations = 100_000
    salt = :crypto.strong_rand_bytes(16)
    digest = :crypto.pbkdf2_hmac(:sha256, password, salt, iterations, 32)
    "$pbkdf2-sha256$#{iterations}$#{Base.encode64(salt)}$#{Base.encode64(digest)}"
  end

  defp verify_password(password, "$pbkdf2-sha256$" <> encoded) do
    case String.split(encoded, "$", parts: 3) do
      [iterations, salt, expected] ->
        with {iterations, ""} <- Integer.parse(iterations),
             {:ok, salt} <- Base.decode64(salt),
             {:ok, expected} <- Base.decode64(expected) do
          actual = :crypto.pbkdf2_hmac(:sha256, password, salt, iterations, byte_size(expected))
          Plug.Crypto.secure_compare(actual, expected)
        else
          _ -> false
        end

      _ ->
        false
    end
  end

  defp verify_password(_password, _hash), do: false
end
