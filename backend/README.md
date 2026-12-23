# Backend API

## Локальный запуск

Скопируйте `.env.example` в `backend/.env`, задайте уникальные `JWT_SECRET`
(не менее 32 символов) и `EDITOR_PASSWORD` (не менее 16 символов), затем
выполните миграции и заполните демо-маршрут:

```powershell
cd backend
..\.venv\Scripts\python.exe -m alembic upgrade head
..\.venv\Scripts\python.exe seed.py
..\.venv\Scripts\python.exe -m uvicorn app.main:app --env-file .env --reload --host 127.0.0.1 --port 8000
```

Файл `.env` не добавляется в Git. Повторный запуск `seed.py` дополняет центральный
маршрут недостающими точками. Названия, координаты и тексты уже существующих
остановок сохраняются; порядок нормализуется только при добавлении точек.

## Flutter-клиент

После запуска API приложение можно запустить в Chrome:

```powershell
cd ..
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Клиент синхронизирует прогресс остановок по стабильному ID установки и
сохраняет его локально при недоступности API. В карточке маршрута команда
«Скачать медиа маршрута офлайн» получает manifest и сохраняет файлы после
проверки размера и SHA-256. Для Android Emulator можно использовать
`http://10.0.2.2:8000`; физическому устройству нужен доступный IP компьютера.

## Docker

Скопируйте корневой `.env.example` в `.env` и задайте собственные секреты до
запуска:

```powershell
docker compose up --build
```

Docker Compose запускает PostgreSQL и API.

Редактор создаётся при первом запуске. Его логин и пароль задаются в `.env`;
демо-пароль в конфигурации не используется.

В приложении администратор входит с этими учётными данными и может добавлять,
редактировать и удалять маршруты и их остановки. Пользователь может
зарегистрироваться в приложении, указав имя, логин и пароль, а затем входить по
логину и паролю. Учётные записи пользователей не получают прав администратора.
Логин должен содержать от 3 до 100 латинских букв, цифр, точек, дефисов или
подчёркиваний; пароль — не менее 8 символов и не более 72 байт в UTF-8.

## Основные эндпоинты

- `POST /api/v1/auth/login`
- `POST /api/v1/auth/register`
- `POST /api/v1/auth/user-login`
- `GET /api/v1/me`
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

Создание, изменение и удаление маршрутов, остановок и медиа доступны только
пользователям с ролью `admin`.
