from pydantic import BaseModel, Field


class StopOut(BaseModel):
    id: str
    sequence_no: int = Field(gt=0)
    title: str
    narration_text: str
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    radius_m: int = Field(ge=10, le=500)

    model_config = {"from_attributes": True}


class RouteOut(BaseModel):
    id: str
    title: str
    description: str
    city: str
    distance_m: int = Field(gt=0)
    duration_min: int = Field(gt=0)
    version: int = Field(gt=0)
    stops: list[StopOut]

    model_config = {"from_attributes": True}
