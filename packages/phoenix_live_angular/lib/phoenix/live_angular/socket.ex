defmodule Phoenix.LiveAngular.Socket do
  @moduledoc """
  Process-local state for one mounted LiveAngular view.

  This struct is intentionally separate from `Phoenix.Socket`. The transport
  socket and its authenticated context are owned by the host application.
  """

  @type t :: %__MODULE__{
          view_id: String.t() | nil,
          epoch: String.t() | nil,
          version: non_neg_integer(),
          public: map(),
          private: map(),
          context: term()
        }

  defstruct view_id: nil,
            epoch: nil,
            version: 0,
            public: %{},
            private: %{},
            context: nil
end
