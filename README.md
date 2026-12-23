# Путевод

Кроссплатформенное приложение-аудиогид по туристическим маршрутам Ставрополя. Проект демонстрирует карты и остановки маршрутов, озвучивание описаний, геолокацию и AR-подсказки. Клиент создан на Flutter; серверная часть — FastAPI с PostgreSQL.

## Возможности

- Загрузка каталога маршрутов из API с переходом на встроенные демонстрационные маршруты, если API недоступен.
- Карта на основе OpenStreetMap, точки маршрута и построение пешего пути через OSRM.
- Локальное сохранение избранного и прогресса прохождения с синхронизацией прогресса с API.
- Озвучивание текста описаний средствами системного TTS.
- Запрос геопозиции по действию пользователя и отображение расстояния до остановок.
- На Android и iOS — обнаружение плоскостей и размещение простой 3D-метки; в Web — предпросмотр камеры и компас.
- Локальный кэш тайлов и медиа; скачивание медиа по манифесту с проверкой размера и SHA-256.
- Регистрация пользователей и административное управление маршрутами через API.

Маршруты и часть геоданных демонстрационные. Проверяйте доступность мест, расписание и условия посещения перед поездкой.

### Ограничения реализации

- Геолокация не отслеживается в фоне: приложение не выполняет непрерывный геозонинг и не запускает озвучивание автоматически при приближении к остановке.
- Озвучивается текст через системный TTS. Загруженные аудиофайлы хранятся как медиа, но приложение не использует их как источник озвучивания.
- AR-метка размещается на обнаруженной плоскости локально и не привязана к географическому положению достопримечательности.
- Размер пакета офлайн-медиа ограничен 250 МБ. Перед скачиванием свободное место не проверяется; отдельной команды очистки кэша медиа в клиенте нет.

## Технологии

- **Клиент:** Flutter, Dart.
- **API:** Python, FastAPI, SQLAlchemy, Alembic.
- **Хранилище:** PostgreSQL в Docker Compose; SQLite доступна для локального запуска и тестов.
- **Карты и маршрутизация:** OpenStreetMap, OSRM.
- **Платформы:** Android, iOS и Web.

## Быстрый запуск

Для клиентской части установите Flutter SDK. Для API в Docker установите Docker Desktop и убедитесь, что Docker Engine запущен.

### 1. Запустить API и базу данных

Из корневой папки проекта в PowerShell создайте локальный `.env`, если его ещё нет:

```powershell
if (-not (Test-Path .env)) {
  Copy-Item .env.example .env
}
```

Задайте в `.env` собственные значения:

- `POSTGRES_PASSWORD` — пароль PostgreSQL;
- `JWT_SECRET` — уникальный секрет длиной не менее 32 символов;
- `EDITOR_PASSWORD` — пароль администратора длиной не менее 16 символов;
- `EDITOR_USERNAME` — логин администратора, по умолчанию `editor`.

Не добавляйте `.env` в Git. После настройки запустите сервисы и заполните демонстрационный маршрут:

```powershell
docker compose up --build -d
docker compose exec api python seed.py
```

Скрипт `seed.py` можно запускать повторно: он создаёт или дополняет центральный демонстрационный маршрут. API будет доступен на `http://127.0.0.1:8000`, документация Swagger — на `http://127.0.0.1:8000/docs`. PostgreSQL доступен с хоста на `127.0.0.1:5433`.

Полезные команды:

```powershell
docker compose ps
docker compose logs -f api
docker compose down
```

`docker compose down` сохраняет данные в Docker volumes. Не используйте `docker compose down -v`, если хотите сохранить базу данных.

### 2. Запустить Flutter Web

```powershell
flutter pub get
flutter run -d web-server --web-hostname=127.0.0.1 --web-port=8090 --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Откройте `http://127.0.0.1:8090`. Для запуска в Chrome вместо `web-server` используйте `-d chrome`.

Если API недоступен, приложение использует встроенный каталог демонстрационных маршрутов. Для Android Emulator адрес API — `http://10.0.2.2:8000`; для физического устройства укажите LAN-IP компьютера и разрешите этот origin в `CORS_ORIGINS`.

### Локальный запуск API без Docker

Инструкции по созданию виртуального окружения, настройке `backend/.env`, миграциям и запуску FastAPI приведены в [README backend](backend/README.md). При таком способе запуска настройки берутся из `backend/.env`; Docker Compose использует корневой `.env`.

## Проверки

Flutter-тесты запускаются из корня проекта:

```powershell
flutter test
```

Для тестов API установите зависимости из `backend/requirements.txt` и следуйте инструкциям в [README backend](backend/README.md).

В пояснительной записке указаны результаты проверок: 30 Flutter-тестов пройдены, `flutter analyze` завершился без замечаний, backend-тесты — 16 пройденных. Интеграционный тест отдельно не подтверждён как запущенный. Проверки GPS, камеры, AR и системного TTS на физических Android/iOS-устройствах не проводились.

## Структура проекта

```text
assets/              изображения и 3D-модели
backend/app/         FastAPI, модели и API-маршруты
backend/alembic/     миграции базы данных
backend/tests/       тесты API и backend
docs/                архитектурные диаграммы и протокол тестирования
lib/data/            встроенные демонстрационные маршруты
lib/screens/         экраны Flutter-приложения
lib/services/        API, карты, прогресс и офлайн-кэш
test/                тесты Flutter-клиента
```

Архитектурные схемы и модели данных: [docs/architecture-diagrams.md](docs/architecture-diagrams.md).

## Дополнительные материалы

Для офлайн-карт предусмотрен профиль собственного тайлового сервера. Импорт данных OpenStreetMap требует около 124 МБ для PBF-файла, дополнительного места для Docker volumes и времени на подготовку тайлов. Папка `map-data/` и загруженные данные не включаются в Git.

```powershell
New-Item -ItemType Directory -Force map-data
Invoke-WebRequest `
  -Uri "https://download.geofabrik.de/russia/north-caucasus-fed-district/north-caucasus-fed-district-latest.osm.pbf" `
  -OutFile "map-data\north-caucasus-fed-district-latest.osm.pbf"
docker compose --profile maps run --rm map-tiles import
docker compose --profile maps up -d map-tiles
```

После импорта тайлы доступны на `http://127.0.0.1:8081/tile/{z}/{x}/{y}.png`. Для их использования в приложении передайте параметры запуска:

```powershell
flutter run -d web-server --web-hostname=127.0.0.1 --web-port=8090 `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000 `
  --dart-define="MAP_TILE_URL_TEMPLATE=http://127.0.0.1:8081/tile/{z}/{x}/{y}.png" `
  --dart-define="MAP_TILE_ATTRIBUTION=© OpenStreetMap contributors"
```

Пешая линия строится публичным OSRM-сервисом проекта OpenStreetMap.de. Для запроса передаются координаты остановок; местоположение пользователя не отправляется. Если сервис недоступен, приложение показывает ошибку и позволяет повторить запрос.

## Данные и атрибуция

- Данные карт © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), лицензия ODbL. Соблюдайте условия лицензии и указывайте атрибуцию при использовании карт.
- Фотографии из Wikimedia Commons используются с атрибуцией авторов: [Тифлисские ворота](https://commons.wikimedia.org/wiki/File:%D0%A2%D0%B8%D1%84%D0%BB%D0%B8%D1%81%D1%81%D0%BA%D0%B8%D0%B5_%D0%B2%D0%BE%D1%80%D0%BE%D1%82%D0%B0.jpg) — Каракорум, CC BY-SA 4.0; [Комсомольский пруд](https://commons.wikimedia.org/wiki/File:%D0%9A%D0%BE%D0%BC%D1%81%D0%BE%D0%BC%D0%BE%D0%BB%D1%8C%D1%81%D0%BA%D0%B8%D0%B9_%D0%BF%D1%80%D1%83%D0%B4_%D0%BB%D0%B5%D1%82%D0%BE%D0%BC.jpg) — Рыбалко Ксения, CC BY 4.0; фотографии [Крепостной горы](https://commons.wikimedia.org/wiki/File:Krepostnaya_mountain_1.jpg) и [Александровского парка](https://commons.wikimedia.org/wiki/File:Chocolate_and_Alexandrovsky_park.jpg) — Tucvbif, CC BY-SA 4.0.
- Демонстрационные остановки подготовлены по материалу [«Куда пойти погулять в Ставрополе»](https://www.tourister.ru/world/europe/russia/city/stavropol/tips/8501). Неуточнённые координаты помечены в приложении как ориентировочные.
