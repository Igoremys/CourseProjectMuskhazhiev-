import os
import subprocess
import sys

from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session

from app.db import Base
from app.models import Route, Stop, User


def _create_database(database_url):
    engine = create_engine(database_url)
    Base.metadata.create_all(bind=engine)
    engine.dispose()


def _run_seed(database_url, backend_dir):
    environment = os.environ.copy()
    environment["DATABASE_URL"] = database_url
    environment["EDITOR_USERNAME"] = "seed-editor"
    environment["EDITOR_PASSWORD"] = "test-seed-password-long-enough"
    result = subprocess.run(
        [sys.executable, "seed.py"],
        cwd=backend_dir,
        env=environment,
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode == 0, result.stdout + result.stderr


def test_seed_creates_all_central_route_stops(tmp_path):
    database_path = tmp_path / "new-seed.db"
    database_url = f"sqlite:///{database_path.as_posix()}"
    backend_dir = os.path.dirname(os.path.dirname(__file__))
    _create_database(database_url)

    _run_seed(database_url, backend_dir)

    engine = create_engine(database_url)
    with Session(engine) as db:
        route = db.get(Route, "stavropol-historic-centre")
        stops = db.scalars(
            select(Stop)
            .where(Stop.route_id == "stavropol-historic-centre")
            .order_by(Stop.sequence_no)
        ).all()
        assert route is not None
        assert len(stops) == 13
        assert [stop.sequence_no for stop in stops] == list(range(1, 14))
        assert stops[0].id == "railway-station"
        assert stops[-1].id == "komsomol-pond"
        assert db.scalar(select(User).where(User.username == "seed-editor")) is not None
    engine.dispose()


def test_seed_fills_missing_stops_without_overwriting_existing_stop_data(tmp_path):
    database_path = tmp_path / "existing-seed.db"
    database_url = f"sqlite:///{database_path.as_posix()}"
    backend_dir = os.path.dirname(os.path.dirname(__file__))
    _create_database(database_url)

    engine = create_engine(database_url)
    with Session(engine) as db:
        route_id = "stavropol-historic-centre"
        route = Route(
            id=route_id,
            title="Custom route title",
            description="Custom route description",
            city="Ставрополь",
            distance_m=4200,
            duration_min=150,
            version=7,
            published=True,
        )
        db.add(route)
        db.add_all(
            [
                Stop(
                    id="railway-station",
                    route_id=route_id,
                    sequence_no=1,
                    title="Custom station title",
                    narration_text="Custom station narration",
                    latitude=45.01,
                    longitude=42.01,
                    radius_m=60,
                ),
                Stop(
                    id="tiflis-gates",
                    route_id=route_id,
                    sequence_no=2,
                    title="Custom gate title",
                    narration_text="Custom gate narration",
                    latitude=45.02,
                    longitude=41.92,
                    radius_m=70,
                ),
            ]
        )
        db.commit()
    engine.dispose()

    _run_seed(database_url, backend_dir)
    _run_seed(database_url, backend_dir)

    engine = create_engine(database_url)
    with Session(engine) as db:
        route = db.get(Route, "stavropol-historic-centre")
        stops = db.scalars(
            select(Stop)
            .where(Stop.route_id == "stavropol-historic-centre")
            .order_by(Stop.sequence_no)
        ).all()
        by_id = {stop.id: stop for stop in stops}
        assert route is not None
        assert route.title == "Custom route title"
        assert route.version == 8
        assert len(stops) == 13
        assert [stop.sequence_no for stop in stops] == list(range(1, 14))
        assert by_id["railway-station"].title == "Custom station title"
        assert by_id["railway-station"].latitude == 45.01
        assert by_id["tiflis-gates"].title == "Custom gate title"
        assert by_id["tiflis-gates"].latitude == 45.02
        assert by_id["tiflis-gates"].sequence_no == 3
    engine.dispose()
