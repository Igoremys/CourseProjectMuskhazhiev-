import io
import os

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, delete
from sqlalchemy.orm import sessionmaker

os.environ.setdefault("JWT_SECRET", "test-only-jwt-secret-at-least-32-chars")
os.environ.setdefault("EDITOR_PASSWORD", "test-editor-password-16")
os.environ.pop("CORS_ORIGINS", None)

from app.db import Base, get_db
from app.main import app
from app.auth import create_access_token
from app.models import MediaAsset, Route, RouteProgress, Stop, User


client = TestClient(app)
TestSessionLocal = None


def clear_database():
    db = TestSessionLocal()
    db.execute(delete(MediaAsset))
    db.execute(delete(Stop))
    db.execute(delete(Route))
    db.execute(delete(RouteProgress))
    db.execute(delete(User))
    db.commit()
    db.close()


@pytest.fixture(autouse=True)
def clean_database(tmp_path):
    global TestSessionLocal
    test_engine = create_engine(
        f"sqlite:///{tmp_path / 'test-api.db'}",
        connect_args={"check_same_thread": False},
    )
    Base.metadata.create_all(bind=test_engine)
    TestSessionLocal = sessionmaker(bind=test_engine, autoflush=False, autocommit=False)

    def override_get_db():
        db = TestSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    clear_database()
    yield
    clear_database()
    app.dependency_overrides.clear()
    test_engine.dispose()


def login_as_editor():
    response = client.post(
        "/api/v1/auth/login",
        json={
            "username": "editor",
            "password": os.environ["EDITOR_PASSWORD"],
        },
    )
    if response.status_code != 200:
        return None
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_public_routes_and_health():
    assert client.get("/health").json()["status"] == "ok"
    assert client.get("/api/v1/routes").status_code == 200
    assert client.get("/api/v1/routes/unknown").status_code == 404


@pytest.mark.parametrize(
    "origin",
    ["http://localhost:8090", "http://127.0.0.1:8090"],
)
def test_flutter_web_origins_are_allowed(origin):
    response = client.options(
        "/api/v1/routes",
        headers={
            "Origin": origin,
            "Access-Control-Request-Method": "GET",
        },
    )
    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == origin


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


def test_non_admin_cannot_manage_routes():
    db = TestSessionLocal()
    db.add(
        User(
            id="ordinary-user",
            username="ordinary-user",
            password_hash="not-used",
            role="user",
        )
    )
    db.commit()
    db.close()
    headers = {
        "Authorization": f"Bearer {create_access_token('ordinary-user', 'user')}"
    }

    response = client.post(
        "/api/v1/routes",
        headers=headers,
        json={
            "id": "forbidden-route",
            "title": "Без доступа",
            "description": "Описание",
            "distance_m": 100,
            "duration_min": 10,
        },
    )

    assert response.status_code == 403


def test_user_registration_login_and_role_isolation():
    registration = client.post(
        "/api/v1/auth/register",
        json={
            "display_name": "  Alex Tourist  ",
            "username": "alex.tourist",
            "password": "secure-user-password",
        },
    )
    assert registration.status_code == 201

    user_headers = {
        "Authorization": f"Bearer {registration.json()['access_token']}"
    }
    profile = client.get("/api/v1/me", headers=user_headers)
    assert profile.status_code == 200
    assert profile.json()["role"] == "user"
    assert profile.json()["display_name"] == "Alex Tourist"

    login = client.post(
        "/api/v1/auth/user-login",
        json={"username": "alex.tourist", "password": "secure-user-password"},
    )
    assert login.status_code == 200
    user_headers["Authorization"] = f"Bearer {login.json()['access_token']}"
    assert client.post(
        "/api/v1/routes",
        headers=user_headers,
        json={
            "id": "user-created-route",
            "title": "Forbidden",
            "description": "Users cannot create routes",
            "distance_m": 100,
            "duration_min": 10,
        },
    ).status_code == 403

    assert client.post(
        "/api/v1/auth/register",
        json={
            "display_name": "Duplicate",
            "username": "alex.tourist",
            "password": "secure-user-password",
        },
    ).status_code == 409


@pytest.mark.parametrize(
    "payload",
    [
        {
            "display_name": "User",
            "username": "listener",
            "password": "short",
        },
        {
            "display_name": "User",
            "username": "invalid name",
            "password": "secure-user-password",
        },
        {
            "display_name": "User",
            "username": "listener",
            "password": "é" * 37,
        },
    ],
)
def test_user_registration_rejects_invalid_fields(payload):
    assert client.post("/api/v1/auth/register", json=payload).status_code == 422


def test_admin_cannot_sign_in_through_user_login():
    assert login_as_editor() is not None
    response = client.post(
        "/api/v1/auth/user-login",
        json={"username": "editor", "password": os.environ["EDITOR_PASSWORD"]},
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
