import os

from dotenv import load_dotenv

load_dotenv()

from app.auth import hash_password
from app.db import SessionLocal
from app.models import Route, Stop, User, utc_now


username = os.getenv("EDITOR_USERNAME", "editor")
password = os.getenv("EDITOR_PASSWORD", "")
if len(password) < 16 or password.lower().startswith("replace-with"):
    raise RuntimeError("Set EDITOR_PASSWORD to a password of at least 16 characters")

db = SessionLocal()
editor = db.query(User).filter(User.username == username).first()
if editor is None:
    db.add(
        User(
            id="seed-editor",
            username=username,
            password_hash=hash_password(password),
            role="admin",
        )
    )

route_id = "stavropol-historic-centre"
central_stops = [
    {
        "id": "railway-station",
        "sequence_no": 1,
        "title": "Железнодорожный вокзал",
        "narration_text": (
            "Начните у исторического здания вокзала. Отсюда путеводитель "
            "предлагает идти к центру по проспекту Карла Маркса — одной из "
            "главных городских улиц, которая в разные эпохи носила другие названия."
        ),
        "latitude": 45.0554891,
        "longitude": 42.0000896,
        "radius_m": 50,
    },
    {
        "id": "ermolov-boulevard",
        "sequence_no": 2,
        "title": "Бульвар генерала Ермолова",
        "narration_text": (
            "Пройдитесь по бульвару вдоль проспекта. Среди первых ориентиров — "
            "памятник городскому начальнику Никифораки. В рассказе о нём можно "
            "вспомнить, как на рубеже XIX и XX веков в городе развивались школы, "
            "лечебницы и городская инфраструктура."
        ),
        "latitude": 45.0549873,
        "longitude": 41.9987053,
        "radius_m": 50,
    },
    {
        "id": "tiflis-gates",
        "sequence_no": 3,
        "title": "Тифлисские ворота",
        "narration_text": (
            "Арка обозначала дорогу на Тифлис. Нынешние ворота — современная "
            "реконструкция исторического сооружения. Рассмотрите кладку и силуэт "
            "арки, затем продолжайте путь по бульвару."
        ),
        "latitude": 45.0521297,
        "longitude": 41.9928418,
        "radius_m": 50,
    },
    {
        "id": "merchant-houses",
        "sequence_no": 4,
        "title": "Купеческий проспект",
        "narration_text": (
            "На проспекте сохранились здания разных эпох: дом Штейнгеля, аптека "
            "Байгера и бывшие торговые дома. Смотрите на фасады и детали, не "
            "заходя на частную территорию."
        ),
        "latitude": 45.0485356,
        "longitude": 41.9827158,
        "radius_m": 50,
    },
    {
        "id": "eternal-glory",
        "sequence_no": 5,
        "title": "Мемориал «Вечная Слава»",
        "narration_text": (
            "Мемориальный ансамбль посвящён участникам Гражданской и Великой "
            "Отечественной войн. Рядом находятся панно «Мы победили!» и музей "
            "«Память». Остановитесь здесь и осмотрите ансамбль бережно и без спешки."
        ),
        "latitude": 45.0478,
        "longitude": 41.9805,
        "radius_m": 50,
    },
    {
        "id": "kazan-cathedral",
        "sequence_no": 6,
        "title": "Казанский собор",
        "narration_text": (
            "Поднимитесь к Казанскому собору на Крепостной горе. Храм и звонницу "
            "восстановили в XXI веке после утраты прежних сооружений. Неподалёку "
            "также находятся церковь Николая Чудотворца и смотровая площадка."
        ),
        "latitude": 45.0497962,
        "longitude": 41.9785061,
        "radius_m": 50,
    },
    {
        "id": "soldier-square",
        "sequence_no": 7,
        "title": "Солдатская площадь",
        "narration_text": (
            "На площади находятся памятник красногвардейцу, фрагмент крепостной "
            "стены, хопёрская палатка и Суворовский крест. Смотровая площадка "
            "открывает вид на северные кварталы. История о роли Суворова в "
            "основании крепости требует аккуратности: автор статьи отмечает, что "
            "его прямое участие не доказано."
        ),
        "latitude": 45.0490,
        "longitude": 41.9768,
        "radius_m": 50,
    },
    {
        "id": "alexander-square",
        "sequence_no": 8,
        "title": "Александровская площадь",
        "narration_text": (
            "Площадь известна фонтанами, цветниками и монументом «Ангел-хранитель» "
            "на высокой колонне. Название напоминает о визите будущего императора "
            "Александра II. Это хорошее место для короткой паузы перед музеем."
        ),
        "latitude": 45.0456673,
        "longitude": 41.9689204,
        "radius_m": 50,
    },
    {
        "id": "local-history-museum",
        "sequence_no": 9,
        "title": "Краеведческий музей",
        "narration_text": (
            "В музее-заповеднике представлены природа, археология, этнография и "
            "история Ставрополья. Среди упомянутых в путеводителе экспонатов — "
            "ископаемые останки южных слонов и эласмотерия. Проверьте расписание "
            "и условия посещения до визита."
        ),
        "latitude": 45.0446619,
        "longitude": 41.9681973,
        "radius_m": 50,
    },
    {
        "id": "lenin-square",
        "sequence_no": 10,
        "title": "Площадь Ленина",
        "narration_text": (
            "На площади соседствуют памятник Ленину, здание правительства края, "
            "Дом книги и краевая библиотека имени Лермонтова. Здесь проходят "
            "городские мероприятия; вид площади может меняться во время праздников."
        ),
        "latitude": 45.0432709,
        "longitude": 41.9692055,
        "radius_m": 50,
    },
    {
        "id": "dzhatdoyev-square",
        "sequence_no": 11,
        "title": "Сквер Андрея Джатдоева",
        "narration_text": (
            "Сквер связан с Театральной площадью и театральной историей города. "
            "На аллее установлен памятник Михаилу Лермонтову; рядом находится "
            "драматический театр его имени."
        ),
        "latitude": 45.0430408,
        "longitude": 41.9661430,
        "radius_m": 50,
    },
    {
        "id": "andrew-cathedral",
        "sequence_no": 12,
        "title": "Андреевский собор",
        "narration_text": (
            "Завершите центральную часть прогулки у Андреевского собора. Его "
            "архитектура связана с русско-византийской традицией; в истории храма "
            "есть период закрытия и последующего возобновления богослужений."
        ),
        "latitude": 45.0443678,
        "longitude": 41.9614308,
        "radius_m": 50,
    },
    {
        "id": "komsomol-pond",
        "sequence_no": 13,
        "title": "Комсомольский пруд",
        "narration_text": (
            "После городских улиц здесь можно сменить темп: пруд окружён зеленью, "
            "а рядом проходят лесные дорожки. В путеводителе также упоминаются "
            "зоны отдыха, кафе и источники «Холодные родники». Выберите разрешённую "
            "дорожку, сделайте паузу у воды и проверьте на месте, какие зоны "
            "отдыха открыты."
        ),
        "latitude": 45.0500186,
        "longitude": 41.9551631,
        "radius_m": 50,
    },
]

route = db.get(Route, route_id)
if route is None:
    route = Route(
        id=route_id,
        title="Центральный маршрут Ставрополя",
        description="Исторические остановки центральной части Ставрополя.",
        city="Ставрополь",
        distance_m=4200,
        duration_min=150,
        version=1,
        published=True,
    )
    route.stops = [Stop(**stop) for stop in central_stops]
    db.add(route)
else:
    existing_stops = (
        db.query(Stop)
        .filter(Stop.route_id == route_id)
        .order_by(Stop.sequence_no)
        .all()
    )
    existing_by_id = {stop.id: stop for stop in existing_stops}
    missing_stops = [
        stop for stop in central_stops if stop["id"] not in existing_by_id
    ]
    if missing_stops:
        canonical_sequences = {
            stop["id"]: stop["sequence_no"] for stop in central_stops
        }
        custom_stops = [
            stop for stop in existing_stops if stop.id not in canonical_sequences
        ]
        custom_stops.sort(key=lambda stop: stop.sequence_no)

        temporary_sequence = max(
            max((stop.sequence_no for stop in existing_stops), default=0),
            len(central_stops),
        ) + 1000
        for index, stop in enumerate(existing_stops):
            stop.sequence_no = temporary_sequence + index
        db.flush()

        for stop in existing_stops:
            sequence = canonical_sequences.get(stop.id)
            if sequence is not None:
                stop.sequence_no = sequence
        for stop in missing_stops:
            db.add(Stop(route_id=route_id, **stop))
        for index, stop in enumerate(
            custom_stops,
            start=len(central_stops) + 1,
        ):
            stop.sequence_no = index

        route.version += 1
        route.updated_at = utc_now()

db.commit()
db.close()
print("Seeded route: stavropol-historic-centre")
