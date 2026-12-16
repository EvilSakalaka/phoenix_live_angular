defmodule Phoenix.LiveAngular.Registry do
  @moduledoc """
  Host-configured allowlist of public view keys to view modules.
  """

  alias Phoenix.LiveAngular.{Authorization, Context, Limits, Protocol, Socket}

  @enforce_keys [:views, :authorization, :limits]
  defstruct [:views, :authorization, :limits]

  @type t :: %__MODULE__{
          views: %{String.t() => module()},
          authorization: module(),
          limits: Limits.t()
        }

  @spec new(map(), keyword()) :: {:ok, t()} | {:error, atom()}
  def new(views, opts \\ [])

  def new(views, opts) when is_map(views) do
    authorization = Keyword.get(opts, :authorization, Authorization.DenyAll)
    configured_limits = Keyword.get(opts, :limits, [])

    with :ok <- validate_authorization(authorization),
         {:ok, limits} <- Limits.new(configured_limits),
         {:ok, validated_views} <- validate_views(views) do
      {:ok, %__MODULE__{views: validated_views, authorization: authorization, limits: limits}}
    end
  end

  def new(_, _), do: {:error, :invalid_views}

  @spec fetch(t(), String.t()) :: {:ok, module()} | {:error, :unknown_view}
  def fetch(%__MODULE__{views: views}, view_key) when is_binary(view_key) do
    case Map.fetch(views, view_key) do
      {:ok, module} -> {:ok, module}
      :error -> {:error, :unknown_view}
    end
  end

  def fetch(%__MODULE__{}, _), do: {:error, :unknown_view}

  @spec authorize_join(t(), String.t(), map(), Context.t()) :: :ok | {:error, atom()}
  def authorize_join(%__MODULE__{} = registry, view_key, params, %Context{} = context)
      when is_map(params) do
    with {:ok, view_module} <- fetch(registry, view_key),
         :ok <- Protocol.validate_view_key(view_key),
         result <-
           registry.authorization.authorize_join(view_module, view_key, params, context),
         :ok <- normalize_authorization_result(result) do
      :ok
    end
  end

  def authorize_join(%__MODULE__{}, _, _, _), do: {:error, :unauthorized}

  @spec authorize_event(t(), String.t(), String.t(), map(), Socket.t() | nil, Context.t()) ::
          :ok | {:error, atom()}
  def authorize_event(
        %__MODULE__{} = registry,
        view_key,
        event_name,
        payload,
        socket,
        %Context{} = context
      )
      when is_map(payload) do
    with {:ok, view_module} <- fetch(registry, view_key),
         :ok <- Protocol.validate_view_key(view_key),
         :ok <- Protocol.validate_event_name(event_name),
         {:ok, event} <-
           Protocol.validate_event(%{
             "id" => "server",
             "name" => event_name,
             "payload" => payload
           }),
         result <-
           registry.authorization.authorize_event(
             view_module,
             view_key,
             event["name"],
             event["payload"],
             socket,
             context
           ),
         :ok <- normalize_authorization_result(result) do
      :ok
    end
  end

  def authorize_event(%__MODULE__{}, _, _, _, _, _), do: {:error, :unauthorized}

  defp validate_views(views) do
    Enum.reduce_while(views, {:ok, %{}}, fn {view_key, view_module}, {:ok, acc} ->
      with :ok <- Protocol.validate_view_key(view_key),
           :ok <- validate_view_module(view_module) do
        {:cont, {:ok, Map.put(acc, view_key, view_module)}}
      else
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  defp validate_view_module(module) when is_atom(module) do
    if Code.ensure_loaded?(module) and function_exported?(module, :mount, 3),
      do: :ok,
      else: {:error, :invalid_view_module}
  end

  defp validate_view_module(_), do: {:error, :invalid_view_module}

  defp validate_authorization(module) when is_atom(module) do
    if Code.ensure_loaded?(module) and
         function_exported?(module, :authorize_join, 4) and
         function_exported?(module, :authorize_event, 6),
       do: :ok,
       else: {:error, :invalid_authorization}
  end

  defp validate_authorization(_), do: {:error, :invalid_authorization}

  defp normalize_authorization_result(:ok), do: :ok
  defp normalize_authorization_result({:error, _}), do: {:error, :unauthorized}
  defp normalize_authorization_result(_), do: {:error, :unauthorized}
end
