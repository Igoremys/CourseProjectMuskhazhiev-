from fastapi.testclient import TestClient
import pytest
from sqlalchemy import delete

from app.db import SessionLocal
from app.main import app
from app.models import Route, Stop


client = TestClient(app)


def clear_routes():
    db = SessionLocal()
    db.execute(delete(Stop))
    db.execute(delete(Route))
    db.commit()
    db.close()


@pytest.fixture(autouse=True)
def clean_database():
    clear_routes()
    yield
    clear_routes()


def test_routes_empty_and_unknown_route():
    clear_routes()
    assert client.get("/api/v1/routes").status_code == 200
    assert client.get("/api/v1/routes").json() == []
    assert client.get("/api/v1/routes/unknown").status_code == 404


def test_seeded_route_contract():
    clear_routes()
    db = SessionLocal()
    route = Route(
        id="test-route",
        title="Тестовый маршрут",
        description="Описание",
        city="Ставрополь",
        distance_m=1000,
        duration_min=30,
        version=1,
        published=True,
    )
    route.stops = [
        Stop(
            id="test-stop",
            sequence_no=1,
            title="Тестовая остановка",
            narration_text="Тестовый рассказ",
            latitude=45.0,
            longitude=41.9,
            radius_m=50,
        )
    ]
    db.add(route)
    db.commit()
    db.close()

    response = client.get("/api/v1/routes/test-route")
    assert response.status_code == 200
    payload = response.json()
    assert payload["id"] == "test-route"
    assert payload["stops"][0]["sequence_no"] == 1
