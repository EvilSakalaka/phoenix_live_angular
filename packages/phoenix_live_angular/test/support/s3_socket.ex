defmodule Phoenix.LiveAngular.S3Socket do
  use Phoenix.Socket

  channel("la:*", Phoenix.LiveAngular.Channel)

  @impl true
  def connect(_params, socket, _connect_info), do: {:ok, socket}

  @impl true
  def id(_socket), do: nil
end
