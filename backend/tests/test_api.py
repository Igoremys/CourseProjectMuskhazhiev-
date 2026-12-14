import io

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import delete

from app.db import SessionLocal
from app.main import app
from app.models import MediaAsset, Route, RouteProgress, Stop, User


client = TestClient(app)


def clear_database():
    db = SessionLocal()
    db.execute(delete(MediaAsset))
    db.execute(delete(Stop))
    db.execute(delete(Route))
    db.execute(delete(RouteProgress))
    db.execute(delete(User))
    db.commit()
    db.close()


@pytest.fixture(autouse=True)
def clean_database():
    clear_database()
    yield
    clear_database()


def login_as_editor():
    response = client.post(
        "/api/v1/auth/login",
        json={"username": "editor", "password": "change-me"},
    )
    if response.status_code != 200:
        return None
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_public_routes_and_health():
    assert client.get("/health").json()["status"] == "ok"
    assert client.get("/api/v1/routes").status_code == 200
    assert client.get("/api/v1/routes/unknown").status_code == 404


def test_login_and_editor_crud():
    assert login_as_editor() is not None
    headers = login_as_editor()

    create = client.post(
        "/api/v1/routes",
        headers=headers,
        json={
            "id": "test-route",
            "title": "Тестовый маршрут",
            "description": "Описание маршрута",
            "city": "Ставрополь",
            "distance_m": 1000,
            "duration_min": 30,
            "published": True,
            "stops": [
                {
                    "id": "test-stop",
                    "sequence_no": 1,
                    "title": "Тестовая остановка",
                    "narration_text": "Тестовый рассказ",
                    "latitude": 45.0,
                    "longitude": 41.9,
                    "radius_m": 50,
                }
            ],
        },
    )
    assert create.status_code == 201

    detail = client.get("/api/v1/routes/test-route")
    assert detail.status_code == 200
    assert detail.json()["stops"][0]["id"] == "test-stop"

    updated = client.patch(
        "/api/v1/routes/test-route",
        headers=headers,
        json={"title": "Обновленный маршрут", "version": 2},
    )
    assert updated.status_code == 200
    assert updated.json()["title"] == "Обновленный маршрут"

    deleted = client.delete("/api/v1/routes/test-route", headers=headers)
    assert deleted.status_code == 204


def test_crud_requires_editor_token():
    response = client.post(
        "/api/v1/routes",
        json={
            "id": "unauthorized",
            "title": "Без доступа",
            "description": "Описание",
            "distance_m": 100,
            "duration_min": 10,
        },
    )
    assert response.status_code == 401


def test_media_manifest_and_progress():
    headers = login_as_editor()
    created = client.post(
        "/api/v1/routes",
        headers=headers,
        json={
            "id": "media-route",
            "title": "Маршрут с медиа",
            "description": "Описание",
            "distance_m": 500,
            "duration_min": 20,
            "published": True,
            "stops": [
                {
                    "id": "media-stop",
                    "sequence_no": 1,
                    "title": "Остановка",
                    "narration_text": "Рассказ",
                    "latitude": 45.0,
                    "longitude": 41.9,
                    "radius_m": 50,
                }
            ],
        },
    )
    assert created.status_code == 201

    uploaded = client.post(
        "/api/v1/routes/media-route/stops/media-stop/media",
        params={"media_type": "audio", "language_code": "ru"},
        headers=headers,
        files={"file": ("narration.mp3", io.BytesIO(b"test-audio"), "audio/mpeg")},
    )
    assert uploaded.status_code == 200
    media_id = uploaded.json()["id"]
    assert uploaded.json()["sha256"]

    manifest = client.get("/api/v1/routes/media-route/manifest")
    assert manifest.status_code == 200
    assert manifest.json()["total_bytes"] == 10
    assert manifest.json()["files"][0]["sha256"] == uploaded.json()["sha256"]

    progress = client.post(
        "/api/v1/progress",
        json={
            "device_id": "test-device",
            "route_id": "media-route",
            "completed_stop_ids": ["media-stop"],
            "last_stop_id": "media-stop",
        },
    )
    assert progress.status_code == 200
    assert progress.json()["completed_stop_ids"] == ["media-stop"]

    fetched = client.get(
        "/api/v1/progress",
        params={"device_id": "test-device", "route_id": "media-route"},
    )
    assert fetched.status_code == 200

    deleted = client.delete(f"/api/v1/media/{media_id}", headers=headers)
    assert deleted.status_code == 204
