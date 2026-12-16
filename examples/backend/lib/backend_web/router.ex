defmodule BackendWeb.Router do
  use BackendWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api", BackendWeb do
    pipe_through :api
  end

  scope "/demo", BackendWeb do
    pipe_through :api

    get "/session", DemoSessionController, :create
  end
end
