# Backend API

## Локальный запуск

```powershell
cd backend
..\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

## Docker

```powershell
docker compose up --build
```

Docker Compose запускает PostgreSQL и API.

## Первый вход редактора

Пользователь создаётся автоматически при первом запуске:

- логин: `editor`
- пароль: `change-me`

Перед production-запуском задайте `EDITOR_PASSWORD` и `JWT_SECRET`.

## Основные эндпоинты

- `POST /api/v1/auth/login`
- `GET /api/v1/routes`
- `GET /api/v1/routes/{route_id}`
- `POST /api/v1/routes`
- `PATCH /api/v1/routes/{route_id}`
- `DELETE /api/v1/routes/{route_id}`
- `POST /api/v1/routes/{route_id}/stops`
- `PATCH /api/v1/routes/{route_id}/stops/{stop_id}`
- `DELETE /api/v1/routes/{route_id}/stops/{stop_id}`
- `POST /api/v1/routes/{route_id}/stops/{stop_id}/media`
- `GET /api/v1/media/{media_id}`
- `DELETE /api/v1/media/{media_id}`
- `GET /api/v1/routes/{route_id}/manifest`
- `POST /api/v1/progress`
- `GET /api/v1/progress`
