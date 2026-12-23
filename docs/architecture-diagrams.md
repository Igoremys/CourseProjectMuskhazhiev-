# Диаграммы проекта

Диаграммы описывают реализованный прототип. Mermaid-блоки ниже — их исходники;
предпросмотр можно открыть в Markdown Preview в VS Code.

## Контекст системы

```mermaid
%%{init: {"theme": "neutral"}}%%
flowchart LR
    Tourist[Турист]
    Admin[Администратор]

    subgraph App[Приложение «Путевод»]
        Client[Flutter-клиент<br/>Android · iOS · Web]
        Device[Службы устройства<br/>GPS · камера · компас · TTS]
    end

    API[FastAPI]
    DB[(SQLAlchemy<br/>PostgreSQL / SQLite)]
    Media[(Файлы медиа<br/>каталог backend)]
    Tiles[Источник тайлов]
    Routing[OSRM<br/>пешая маршрутизация]

    Tourist --> Client
    Admin --> Client
    Client --> Device
    Client -->|HTTP / JSON| API
    API --> DB
    API --> Media
    Client -->|запрос тайлов| Tiles
    Client -->|координаты остановок| Routing
```

## Контейнеры и хранение данных

```mermaid
%%{init: {"theme": "neutral"}}%%
flowchart LR
    subgraph Device[Устройство пользователя]
        UI[Flutter UI]
        Services[Клиентские сервисы]
        Prefs[(SharedPreferences)]
        Cache[(Файловый кэш<br/>медиа и тайлов)]
        UI --> Services
        Services --> Prefs
        Services --> Cache
    end

    subgraph Backend[Backend]
        API[FastAPI<br/>endpoint-функции]
        ORM[SQLAlchemy]
        DB[(PostgreSQL<br/>Docker)]
        Files[(Каталог медиа<br/>Docker volume)]
        API --> ORM
        ORM --> DB
        API --> Files
    end

    SQLite[(SQLite<br/>локальный запуск и тесты)]
    Tiles[Сервер тайлов]
    OSRM[OSRM]

    Services -->|HTTP / JSON| API
    Services -->|HTTP| Tiles
    Services -->|HTTP: координаты остановок| OSRM
    ORM -.->|альтернатива PostgreSQL| SQLite
```

## Компоненты Flutter-клиента

```mermaid
%%{init: {"theme": "neutral"}}%%
flowchart TB
    Screens[Экраны приложения]
    Catalog[RouteCatalogService]
    Progress[RouteProgressStore]
    Media[RouteOfflineContentService]
    Maps[OfflineMapService<br/>MapTileCacheManager]
    Location[LocationService]
    Detail[RouteDetailScreen<br/>FlutterTts]
    AR[ArScreen]
    Account[AccountService]

    API[FastAPI]
    Tiles[Источник тайлов]
    Samples[Встроенные sample_routes]
    Preferences[(SharedPreferences)]
    Files[(Локальные файлы)]
    TileCache[(Кэш тайлов)]
    OS[Службы устройства]

    Screens --> Catalog
    Screens --> Progress
    Screens --> Media
    Screens --> Maps
    Screens --> Location
    Screens --> Detail
    Screens --> AR
    Screens --> Account

    Catalog -->|каталог; при ошибке — fallback| API
    Catalog --> Samples
    Progress --> Preferences
    Progress -->|синхронизация| API
    Media -->|manifest и файлы| API
    Media -->|проверка SHA-256| Files
    Maps --> TileCache
    Maps -->|настроенный источник| Tiles
    Location --> OS
    Detail --> OS
    AR --> OS
    Account -->|вход и регистрация| API
```

## Модель данных backend

```mermaid
%%{init: {"theme": "neutral"}}%%
erDiagram
    direction LR

    routes {
        string id PK
        string title
        text description
        string city
        int distance_m
        int duration_min
        int version
        boolean published
        datetime updated_at
    }

    stops {
        string id PK
        string route_id FK
        int sequence_no
        string title
        text narration_text
        float latitude
        float longitude
        int radius_m
    }

    media_assets {
        string id PK
        string stop_id FK
        string media_type
        string filename
        string stored_name UK
        string object_key
        string language_code
        int size_bytes
        string sha256
        datetime uploaded_at
    }

    users {
        string id PK
        string username UK
        string password_hash
        string role
        string auth_provider
        string display_name
        datetime created_at
    }

    route_progress {
        int id PK
        string device_id
        string route_id
        text completed_stop_ids
        string last_stop_id
        datetime updated_at
    }

    routes ||--o{ stops : contains
    stops ||--o{ media_assets : has
```

`route_progress.route_id` и `last_stop_id` хранятся как строки без внешних ключей.
Таблица прогресса уникальна по паре `device_id`, `route_id`; связи с `USER` нет.

## Варианты использования

```mermaid
%%{init: {"theme": "neutral"}}%%
flowchart LR
    Tourist[Турист]
    Admin[Администратор]

    subgraph App[Приложение «Путевод»]
        Catalog[Открыть каталог и маршрут]
        Map[Посмотреть карту и своё место]
        TTS[Озвучить текст системным TTS]
        AR[Разместить AR-метку]
        Save[Сохранить маршрут и прогресс]
        Login[Войти как администратор]
        Manage[Управлять маршрутами, остановками и медиа]
    end

    Tourist --> Catalog
    Tourist --> Map
    Tourist --> TTS
    Tourist --> AR
    Tourist --> Save

    Admin --> Login
    Login --> Manage
```

## Сценарий прогулки

```mermaid
%%{init: {"theme": "neutral"}}%%
flowchart LR
    Catalog[Каталог] --> Route[Выбрать маршрут]
    Route --> Stops[Открыть карту или список остановок]
    Stops --> Stop[Открыть остановку]
    Stops -->|«Моё место»| GPS[Запросить геопозицию]
    GPS --> Nearby[Показать расстояние до остановок]
    Nearby --> Stop
    Stop --> Action{Действие}
    Action -->|Рассказ| TTS[Озвучить текст системным TTS]
    Action -->|Посещение| Progress[Отметить остановку]
    Progress --> Save[Сохранить прогресс локально]
    Action -->|AR на мобильном устройстве| AR[Разместить метку на плоскости]
```

## Взаимодействие с остановкой

```mermaid
%%{init: {"theme": "neutral"}}%%
sequenceDiagram
    actor Tourist as Турист
    participant Screen as Экран маршрута или карты
    participant TTS as FlutterTts
    participant Speech as Синтез речи ОС
    participant Location as LocationService
    participant GPS as Геолокация ОС

    Tourist->>Screen: Открыть остановку
    alt Озвучить описание
        Tourist->>Screen: Нажать «Озвучить»
        Screen->>TTS: speak(название + описание)
        TTS->>Speech: Передать текст
        Speech-->>Tourist: Воспроизвести речь
    else Посмотреть своё место
        Tourist->>Screen: Нажать «Моё место»
        Screen->>Location: Запросить позицию
        Location->>GPS: Проверить разрешение и получить координаты
        GPS-->>Location: Координаты и точность
        Location-->>Screen: Текущая позиция
        Screen-->>Tourist: Показать позицию и расстояние до остановок
    end
```
