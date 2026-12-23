import hashlib
import json
import os
import re
import uuid
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import Depends, FastAPI, HTTPException, Request, UploadFile, File, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, selectinload

from .auth import create_access_token, get_current_user, hash_password, require_admin, verify_password
from .db import get_db
from .models import MediaAsset, Route, RouteProgress, Stop, User, utc_now
from .schemas import (
    LoginRequest,
    MediaOut,
    OfflineManifest,
    ProgressOut,
    ProgressUpdate,
    RouteCreate,
    RouteOut,
    RouteUpdate,
    StopCreate,
    StopUpdate,
    TokenOut,
    UserRegistrationRequest,
)


BASE_DIR = Path(__file__).resolve().parent.parent
MEDIA_DIR = Path(os.getenv("MEDIA_DIR", BASE_DIR / "media"))
MAX_UPLOAD_BYTES = int(os.getenv("MAX_UPLOAD_BYTES", str(50 * 1024 * 1024)))
MEDIA_DIR.mkdir(parents=True, exist_ok=True)

def sort_stops(route: Route) -> None:
    route.stops.sort(key=lambda stop: stop.sequence_no)


def route_with_stops(db: Session, route_id: str) -> Route | None:
    return db.scalar(
        select(Route)
        .where(Route.id == route_id)
        .options(selectinload(Route.stops).selectinload(Stop.media))
    )


def ensure_editor():
    secret = os.getenv("JWT_SECRET", "")
    password = os.getenv("EDITOR_PASSWORD", "")
    if len(secret) < 32 or secret.lower().startswith(
        ("change-me", "replace-with", "secret")
    ):
        raise RuntimeError("Set JWT_SECRET to a unique secret of at least 32 characters")
    if len(password) < 16 or password.lower().startswith("replace-with"):
        raise RuntimeError("Set EDITOR_PASSWORD to a password of at least 16 characters")

    db = next(get_db())
    try:
        username = os.getenv("EDITOR_USERNAME", "editor")
        user = db.scalar(select(User).where(User.username == username))
        if user is None:
            db.add(
                User(
                    id=str(uuid.uuid4()),
                    username=username,
                    password_hash=hash_password(password),
                    role="admin",
                )
            )
            db.commit()
    finally:
        db.close()


@asynccontextmanager
async def lifespan(_: FastAPI):
    ensure_editor()
    yield


app = FastAPI(
    title="Путевод API",
    version="2.0.0",
    description="Каталог маршрутов, медиа-файлы, офлайн-манифесты и прогресс аудиогида.",
    lifespan=lifespan,
)

allowed_origins = os.getenv(
    "CORS_ORIGINS",
    "http://localhost:8080,http://127.0.0.1:8080,"
    "http://localhost:8090,http://127.0.0.1:8090",
).split(",")
app.add_middleware(
    CORSMiddleware,
    allow_origins=[origin.strip() for origin in allowed_origins if origin.strip()],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health():
    return {"status": "ok", "service": "audio-guide-api"}


@app.post("/api/v1/auth/login", response_model=TokenOut)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(User.username == payload.username))
    if (
        user is None
        and payload.username == os.getenv("EDITOR_USERNAME", "editor")
        and payload.password == os.getenv("EDITOR_PASSWORD")
        and len(payload.password) >= 16
    ):
        user = User(
            id=str(uuid.uuid4()),
            username=payload.username,
            password_hash=hash_password(payload.password),
            role="admin",
        )
        db.add(user)
        db.commit()
        db.refresh(user)
    if (
        user is None
        or user.role != "admin"
        or not verify_password(payload.password, user.password_hash)
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username or password",
        )
    return TokenOut(access_token=create_access_token(user.username, user.role))


@app.post("/api/v1/auth/register", response_model=TokenOut, status_code=201)
def register_user(payload: UserRegistrationRequest, db: Session = Depends(get_db)):
    if db.scalar(select(User).where(User.username == payload.username)):
        raise HTTPException(status_code=409, detail="Username is already registered")

    user = User(
        id=str(uuid.uuid4()),
        username=payload.username,
        password_hash=hash_password(payload.password),
        role="user",
        auth_provider="password",
        display_name=payload.display_name,
    )
    db.add(user)
    try:
        db.commit()
    except IntegrityError as error:
        db.rollback()
        if db.scalar(select(User).where(User.username == payload.username)):
            raise HTTPException(
                status_code=409,
                detail="Username is already registered",
            ) from error
        raise

    return TokenOut(access_token=create_access_token(user.username, user.role))


@app.post("/api/v1/auth/user-login", response_model=TokenOut)
def login_user(payload: LoginRequest, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(User.username == payload.username))
    if (
        user is None
        or user.role != "user"
        or user.auth_provider != "password"
        or not verify_password(payload.password, user.password_hash)
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username or password",
        )
    return TokenOut(access_token=create_access_token(user.username, user.role))


@app.get("/api/v1/me")
def me(user: User = Depends(get_current_user)):
    return {
        "id": user.id,
        "username": user.username,
        "display_name": user.display_name or user.username,
        "role": user.role,
        "auth_provider": user.auth_provider,
    }


@app.get("/api/v1/routes", response_model=list[RouteOut])
def list_routes(
    city: str | None = None,
    search: str | None = None,
    db: Session = Depends(get_db),
):
    statement = (
        select(Route)
        .where(Route.published.is_(True))
        .options(selectinload(Route.stops).selectinload(Stop.media))
        .order_by(Route.title)
    )
    if city:
        statement = statement.where(Route.city.ilike(f"%{city}%"))
    if search:
        statement = statement.where(
            Route.title.ilike(f"%{search}%") | Route.description.ilike(f"%{search}%")
        )
    routes = db.scalars(statement).all()
    for route in routes:
        sort_stops(route)
    return routes


@app.get("/api/v1/routes/{route_id}", response_model=RouteOut)
def get_route(route_id: str, db: Session = Depends(get_db)):
    route = db.scalar(
        select(Route)
        .where(Route.id == route_id, Route.published.is_(True))
        .options(selectinload(Route.stops).selectinload(Stop.media))
    )
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    sort_stops(route)
    return route


@app.post("/api/v1/routes", response_model=RouteOut, status_code=201)
def create_route(
    payload: RouteCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    if db.scalar(select(Route).where(Route.id == payload.id)):
        raise HTTPException(status_code=409, detail="Route id already exists")

    stop_ids = [stop.id for stop in payload.stops]
    if len(stop_ids) != len(set(stop_ids)):
        raise HTTPException(status_code=422, detail="Stop ids must be unique")
    stop_sequences = [stop.sequence_no for stop in payload.stops]
    if len(stop_sequences) != len(set(stop_sequences)):
        raise HTTPException(status_code=422, detail="Stop sequence numbers must be unique")

    route = Route(
        id=payload.id,
        title=payload.title,
        description=payload.description,
        city=payload.city,
        distance_m=payload.distance_m,
        duration_min=payload.duration_min,
        published=payload.published,
        version=1,
    )
    route.stops = [
        Stop(
            id=stop.id,
            sequence_no=stop.sequence_no,
            title=stop.title,
            narration_text=stop.narration_text,
            latitude=stop.latitude,
            longitude=stop.longitude,
            radius_m=stop.radius_m,
        )
        for stop in payload.stops
    ]
    db.add(route)
    db.commit()
    db.refresh(route)
    sort_stops(route)
    return route


@app.patch("/api/v1/routes/{route_id}", response_model=RouteOut)
def update_route(
    route_id: str,
    payload: RouteUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    route = route_with_stops(db, route_id)
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(route, field, value)
    route.version += 1
    route.updated_at = utc_now()
    db.commit()
    db.refresh(route)
    sort_stops(route)
    return route


@app.delete("/api/v1/routes/{route_id}", status_code=204)
def delete_route(
    route_id: str,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    route = route_with_stops(db, route_id)
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    db.delete(route)
    db.commit()
    return None


@app.post("/api/v1/routes/{route_id}/stops", response_model=RouteOut, status_code=201)
def add_stop(
    route_id: str,
    payload: StopCreate,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    route = route_with_stops(db, route_id)
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    if db.scalar(select(Stop).where(Stop.id == payload.id)):
        raise HTTPException(status_code=409, detail="Stop id already exists")
    if db.scalar(
        select(Stop).where(
            Stop.route_id == route_id,
            Stop.sequence_no == payload.sequence_no,
        )
    ):
        raise HTTPException(status_code=409, detail="Sequence number already used")

    route.stops.append(
        Stop(
            id=payload.id,
            sequence_no=payload.sequence_no,
            title=payload.title,
            narration_text=payload.narration_text,
            latitude=payload.latitude,
            longitude=payload.longitude,
            radius_m=payload.radius_m,
        )
    )
    route.version += 1
    db.commit()
    db.refresh(route)
    sort_stops(route)
    return route


@app.patch("/api/v1/routes/{route_id}/stops/{stop_id}", response_model=RouteOut)
def update_stop(
    route_id: str,
    stop_id: str,
    payload: StopUpdate,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    route = route_with_stops(db, route_id)
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    stop = next((item for item in route.stops if item.id == stop_id), None)
    if stop is None:
        raise HTTPException(status_code=404, detail="Stop not found")

    values = payload.model_dump(exclude_unset=True)
    if "sequence_no" in values:
        existing = db.scalar(
            select(Stop).where(
                Stop.route_id == route_id,
                Stop.sequence_no == values["sequence_no"],
                Stop.id != stop_id,
            )
        )
        if existing:
            raise HTTPException(status_code=409, detail="Sequence number already used")
    for field, value in values.items():
        setattr(stop, field, value)
    route.version += 1
    db.commit()
    db.refresh(route)
    sort_stops(route)
    return route


@app.delete("/api/v1/routes/{route_id}/stops/{stop_id}", status_code=204)
def delete_stop(
    route_id: str,
    stop_id: str,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    route = route_with_stops(db, route_id)
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    stop = next((item for item in route.stops if item.id == stop_id), None)
    if stop is None:
        raise HTTPException(status_code=404, detail="Stop not found")
    db.delete(stop)
    route.version += 1
    db.commit()
    return None


@app.post("/api/v1/routes/{route_id}/stops/{stop_id}/media", response_model=MediaOut)
async def upload_media(
    request: Request,
    route_id: str,
    stop_id: str,
    media_type: str,
    language_code: str = "ru",
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    route = route_with_stops(db, route_id)
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    stop = next((item for item in route.stops if item.id == stop_id), None)
    if stop is None:
        raise HTTPException(status_code=404, detail="Stop not found")
    if media_type not in {"audio", "image", "model"}:
        raise HTTPException(status_code=422, detail="media_type must be audio, image, or model")
    if not re.fullmatch(r"[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})?", language_code):
        raise HTTPException(status_code=422, detail="Invalid language_code")

    original_name = Path(file.filename or "upload").name
    suffix = Path(original_name).suffix.lower()
    allowed_suffixes = {
        "audio": {".mp3", ".m4a", ".wav", ".ogg"},
        "image": {".jpg", ".jpeg", ".png", ".webp"},
        "model": {".glb", ".gltf"},
    }
    if suffix not in allowed_suffixes[media_type]:
        raise HTTPException(status_code=422, detail="File type is not allowed for media_type")

    asset_id = str(uuid.uuid4())
    stored_name = f"{asset_id}{suffix}"
    destination = MEDIA_DIR / stored_name
    sha = hashlib.sha256()
    size = 0
    try:
        with destination.open("wb") as output:
            while True:
                chunk = await file.read(1024 * 1024)
                if not chunk:
                    break
                size += len(chunk)
                if size > MAX_UPLOAD_BYTES:
                    raise HTTPException(status_code=413, detail="Uploaded file is too large")
                sha.update(chunk)
                output.write(chunk)
    except Exception:
        if destination.exists():
            destination.unlink()
        raise

    checksum = sha.hexdigest()
    media = MediaAsset(
        id=asset_id,
        stop_id=stop_id,
        media_type=media_type,
        filename=original_name,
        stored_name=stored_name,
        object_key=f"media/{stored_name}",
        language_code=language_code,
        size_bytes=size,
        sha256=checksum,
    )
    db.add(media)
    db.commit()
    db.refresh(media)
    return MediaOut(
        id=media.id,
        stop_id=media.stop_id,
        media_type=media.media_type,
        filename=media.filename,
        size_bytes=media.size_bytes,
        sha256=media.sha256,
        url=str(request.url_for("download_media", media_id=media.id)),
        uploaded_at=media.uploaded_at,
    )


@app.get("/api/v1/media/{media_id}", name="download_media")
def download_media(media_id: str, db: Session = Depends(get_db)):
    media = db.scalar(select(MediaAsset).where(MediaAsset.id == media_id))
    if media is None:
        raise HTTPException(status_code=404, detail="Media not found")
    path = MEDIA_DIR / media.stored_name
    if not path.exists():
        raise HTTPException(status_code=404, detail="Media file missing")
    return FileResponse(path, filename=media.filename)


@app.delete("/api/v1/media/{media_id}", status_code=204)
def delete_media(
    media_id: str,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
):
    del admin
    media = db.scalar(select(MediaAsset).where(MediaAsset.id == media_id))
    if media is None:
        raise HTTPException(status_code=404, detail="Media not found")
    db.delete(media)
    db.commit()
    path = MEDIA_DIR / media.stored_name
    if path.exists():
        path.unlink()
    return None


@app.get("/api/v1/routes/{route_id}/manifest", response_model=OfflineManifest)
def route_manifest(request: Request, route_id: str, db: Session = Depends(get_db)):
    route = db.scalar(
        select(Route)
        .where(Route.id == route_id, Route.published.is_(True))
        .options(selectinload(Route.stops).selectinload(Stop.media))
    )
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    files = []
    total = 0
    for stop in route.stops:
        for media in stop.media:
            url = str(request.url_for("download_media", media_id=media.id))
            files.append(
                {
                    "stop_id": stop.id,
                    "kind": media.media_type,
                    "url": url,
                    "size_bytes": media.size_bytes,
                    "sha256": media.sha256,
                }
            )
            total += media.size_bytes
    return OfflineManifest(
        route_id=route.id,
        version=route.version,
        total_bytes=total,
        files=files,
    )


@app.post("/api/v1/progress", response_model=ProgressOut)
def update_progress(payload: ProgressUpdate, db: Session = Depends(get_db)):
    progress = db.scalar(
        select(RouteProgress).where(
            RouteProgress.device_id == payload.device_id,
            RouteProgress.route_id == payload.route_id,
        )
    )
    completed = json.dumps(list(dict.fromkeys(payload.completed_stop_ids)), ensure_ascii=False)
    if progress is None:
        progress = RouteProgress(
            device_id=payload.device_id,
            route_id=payload.route_id,
            completed_stop_ids=completed,
            last_stop_id=payload.last_stop_id,
        )
        db.add(progress)
    else:
        progress.completed_stop_ids = completed
        progress.last_stop_id = payload.last_stop_id
        progress.updated_at = utc_now()
    db.commit()
    db.refresh(progress)
    return ProgressOut(
        device_id=progress.device_id,
        route_id=progress.route_id,
        completed_stop_ids=json.loads(progress.completed_stop_ids),
        last_stop_id=progress.last_stop_id,
        updated_at=progress.updated_at,
    )


@app.get("/api/v1/progress", response_model=ProgressOut)
def get_progress(device_id: str, route_id: str, db: Session = Depends(get_db)):
    progress = db.scalar(
        select(RouteProgress).where(
            RouteProgress.device_id == device_id,
            RouteProgress.route_id == route_id,
        )
    )
    if progress is None:
        raise HTTPException(status_code=404, detail="Progress not found")
    return ProgressOut(
        device_id=progress.device_id,
        route_id=progress.route_id,
        completed_stop_ids=json.loads(progress.completed_stop_ids),
        last_stop_id=progress.last_stop_id,
        updated_at=progress.updated_at,
    )
