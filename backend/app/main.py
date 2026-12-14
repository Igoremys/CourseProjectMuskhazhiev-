from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from .db import Base, engine, get_db
from .models import Route
from .schemas import RouteOut


app = FastAPI(title="Путевод API", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET"],
    allow_headers=["*"],
)
Base.metadata.create_all(bind=engine)


@app.get("/api/v1/routes", response_model=list[RouteOut])
def list_routes(db: Session = Depends(get_db)):
    routes = db.scalars(
        select(Route)
        .where(Route.published.is_(True))
        .options(selectinload(Route.stops))
        .order_by(Route.title)
    ).all()
    return routes


@app.get("/api/v1/routes/{route_id}", response_model=RouteOut)
def get_route(route_id: str, db: Session = Depends(get_db)):
    route = db.scalar(
        select(Route)
        .where(Route.id == route_id, Route.published.is_(True))
        .options(selectinload(Route.stops))
    )
    if route is None:
        raise HTTPException(status_code=404, detail="Route not found")
    route.stops.sort(key=lambda stop: stop.sequence_no)
    return route
