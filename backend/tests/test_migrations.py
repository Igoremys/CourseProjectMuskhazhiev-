import os
import subprocess
import sys

from sqlalchemy import create_engine, inspect, text


def test_initial_migration_creates_empty_sqlite_schema(tmp_path):
    database_path = tmp_path / "empty.db"
    backend_dir = os.path.dirname(os.path.dirname(__file__))
    environment = os.environ.copy()
    environment["DATABASE_URL"] = f"sqlite:///{database_path.as_posix()}"
    result = subprocess.run(
        [sys.executable, "-m", "alembic", "upgrade", "head"],
        cwd=backend_dir,
        env=environment,
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode == 0, result.stdout + result.stderr

    engine = create_engine(f"sqlite:///{database_path}")
    assert {
        "users",
        "routes",
        "stops",
        "media_assets",
        "route_progress",
        "alembic_version",
    } <= set(inspect(engine).get_table_names())
    assert "vk_login_flows" not in set(inspect(engine).get_table_names())
    engine.dispose()


def test_initial_migration_preserves_existing_sqlite_data(tmp_path):
    database_path = tmp_path / "existing.db"
    engine = create_engine(f"sqlite:///{database_path}")
    with engine.begin() as connection:
        connection.execute(
            text(
                "CREATE TABLE routes ("
                "id VARCHAR PRIMARY KEY, title VARCHAR(160) NOT NULL, "
                "description TEXT NOT NULL, distance_m INTEGER NOT NULL, "
                "duration_min INTEGER NOT NULL)"
            )
        )
        connection.execute(
            text(
                "INSERT INTO routes (id, title, description, distance_m, duration_min) "
                "VALUES ('legacy-route', 'Legacy', 'Existing route', 1200, 40)"
            )
        )
    engine.dispose()

    backend_dir = os.path.dirname(os.path.dirname(__file__))
    environment = os.environ.copy()
    environment["DATABASE_URL"] = f"sqlite:///{database_path.as_posix()}"
    result = subprocess.run(
        [sys.executable, "-m", "alembic", "upgrade", "head"],
        cwd=backend_dir,
        env=environment,
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode == 0, result.stdout + result.stderr

    migrated_engine = create_engine(f"sqlite:///{database_path}")
    inspector = inspect(migrated_engine)
    assert {"users", "routes", "stops", "media_assets", "route_progress"} <= set(
        inspector.get_table_names()
    )
    assert {
        "city",
        "version",
        "published",
        "updated_at",
    } <= {column["name"] for column in inspector.get_columns("routes")}
    assert {
        "auth_provider",
        "display_name",
    } <= {column["name"] for column in inspector.get_columns("users")}
    assert "vk_subject" not in {
        column["name"] for column in inspector.get_columns("users")
    }
    assert "vk_login_flows" not in inspector.get_table_names()
    with migrated_engine.connect() as connection:
        row = connection.execute(
            text(
                "SELECT id, title, city, version, published "
                "FROM routes WHERE id = 'legacy-route'"
            )
        ).one()
        assert row == ("legacy-route", "Legacy", "Ставрополь", 1, 1)
        revision = connection.execute(
            text("SELECT version_num FROM alembic_version")
        ).scalar_one()
        assert revision == "20261215_02"
    migrated_engine.dispose()
