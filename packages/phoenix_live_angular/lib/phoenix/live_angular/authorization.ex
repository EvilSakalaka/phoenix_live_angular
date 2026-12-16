defmodule Phoenix.LiveAngular.Authorization do
  @moduledoc """
  Explicit host authorization contract for joins and events.
  """

  alias Phoenix.LiveAngular.{Context, Socket}

  @callback authorize_join(
              view_module :: module(),
              view_key :: String.t(),
              params :: map(),
              context :: Context.t()
            ) :: :ok | {:error, term()}

  @callback authorize_event(
              view_module :: module(),
              view_key :: String.t(),
              event_name :: String.t(),
              payload :: map(),
              socket :: Socket.t() | nil,
              context :: Context.t()
            ) :: :ok | {:error, term()}
end
