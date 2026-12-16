ExUnit.start()

Ecto.Migrator.run(Backend.Repo, Application.app_dir(:backend, "priv/repo/migrations"), :up,
  all: true
)
