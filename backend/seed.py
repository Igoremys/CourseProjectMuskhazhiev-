from app.auth import hash_password
from app.db import Base, SessionLocal, engine
from app.models import Route, Stop, User


Base.metadata.create_all(bind=engine)
db = SessionLocal()

editor = db.query(User).filter(User.username == "editor").first()
if editor is None:
    db.add(
        User(
            id="seed-editor",
            username="editor",
            password_hash=hash_password("change-me"),
            role="admin",
        )
    )

for route_id in ("stavropol-historic-centre", "stavropol-central"):
    existing = db.get(Route, route_id)
    if existing is not None:
        db.delete(existing)
        db.flush()

route = Route(
    id="stavropol-historic-centre",
    title="Центральный маршрут Ставрополя",
    description="Исторические остановки центральной части Ставрополя.",
    city="Ставрополь",
    distance_m=4200,
    duration_min=150,
    version=1,
    published=True,
)
route.stops = [
    Stop(
        id="railway-station",
        sequence_no=1,
        title="Ставрополь",
        narration_text="Начало центрального маршрута у железнодорожного вокзала.",
        latitude=45.0185,
        longitude=41.9761,
        radius_m=50,
    ),
    Stop(
        id="tiflis-gates",
        sequence_no=2,
        title="Тифлисские ворота",
        narration_text="Крепостные ворота как символ исторического Ставрополя.",
        latitude=45.0439,
        longitude=41.9725,
        radius_m=50,
    ),
]

db.add(route)
db.commit()
db.close()
print("Seeded route: stavropol-historic-centre")
