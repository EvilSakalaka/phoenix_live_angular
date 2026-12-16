defmodule BackendWeb.Router do
  use BackendWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
    plug :fetch_session
    plug Plug.CSRFProtection
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug Plug.CSRFProtection
  end

  scope "/", BackendWeb do
    pipe_through :browser

    get "/", FrontendController, :index
  end

  scope "/api", BackendWeb do
    pipe_through :api

    get "/auth/csrf", AuthController, :csrf
    get "/auth/me", AuthController, :me
    post "/auth/register", AuthController, :register
    post "/auth/login", AuthController, :login
    post "/auth/logout", AuthController, :logout
  end

  scope "/angular", BackendWeb do
    pipe_through :browser

    get "/", FrontendController, :index
    get "/*path", FrontendController, :index
  end
end
