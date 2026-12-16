defmodule BackendWeb.FrontendController do
  use BackendWeb, :controller

  @frontend_index Application.app_dir(:backend, "priv/static/angular/index.html")

  @doc "Serves the Angular shell for HTML navigation under /angular/."
  def index(conn, params) do
    if asset_path?(params["path"]) do
      send_resp(conn, :not_found, "Not Found")
    else
      send_frontend_index(conn)
    end
  end

  defp asset_path?(nil), do: false

  defp asset_path?(path) when is_list(path) do
    Enum.any?(path, &String.contains?(&1, "."))
  end

  defp asset_path?(_path), do: true

  defp send_frontend_index(conn) do
    if File.regular?(@frontend_index) do
      send_file(conn, :ok, @frontend_index)
    else
      send_resp(conn, :not_found, "Angular frontend is not built")
    end
  end
end
