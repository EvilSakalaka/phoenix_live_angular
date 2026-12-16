defmodule BackendWeb.LiveAngularSocket do
  use Phoenix.Socket

  alias Phoenix.LiveAngular.Context

  channel("la:*", Phoenix.LiveAngular.Channel)

  @impl true
  def connect(_params, socket, %{session: session}) do
    with {:ok, user_id} <- authenticated_user(session),
         {:ok, registry} <- Backend.LiveAngular.registry() do
      {:ok,
       socket
       |> Phoenix.Socket.assign(:live_angular_registry, registry)
       |> Phoenix.Socket.assign(:live_angular_context, Context.new(%{user_id: user_id}))}
    end
  end

  def connect(_params, _socket, _connect_info), do: :error

  @impl true
  def id(%Phoenix.Socket{assigns: %{live_angular_context: %Context{data: %{user_id: user_id}}}}),
    do: "live-angular:user:#{user_id}"

  def id(_socket), do: nil

  defp authenticated_user(session) when is_map(session) do
    case Map.get(session, :demo_user_id) || Map.get(session, "demo_user_id") do
      7 -> {:ok, 7}
      _ -> :error
    end
  end

  defp authenticated_user(_), do: :error
end
