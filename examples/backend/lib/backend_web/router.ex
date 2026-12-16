defmodule BackendWeb.Router do
  use BackendWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :browser do
    plug :accepts, ["html"]
  end

  scope "/", BackendWeb do
    pipe_through :browser

    get "/", FrontendController, :index
  end

  scope "/api", BackendWeb do
    pipe_through :api
  end

  scope "/demo", BackendWeb do
    pipe_through :api

    get "/session", DemoSessionController, :create
  end

  scope "/angular", BackendWeb do
    pipe_through :browser

    get "/", FrontendController, :index
    get "/*path", FrontendController, :index
  end
end
