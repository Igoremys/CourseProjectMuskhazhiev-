from datetime import datetime

from pydantic import BaseModel, Field, field_validator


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


class StopCreate(BaseModel):
    id: str = Field(min_length=1, max_length=100)
    sequence_no: int = Field(gt=0)
    title: str = Field(min_length=1, max_length=160)
    narration_text: str = Field(min_length=1)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    radius_m: int = Field(ge=10, le=500)


class StopUpdate(BaseModel):
    sequence_no: int | None = Field(default=None, gt=0)
    title: str | None = Field(default=None, min_length=1, max_length=160)
    narration_text: str | None = Field(default=None, min_length=1)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    radius_m: int | None = Field(default=None, ge=10, le=500)


class RouteCreate(BaseModel):
    id: str = Field(min_length=1, max_length=100)
    title: str = Field(min_length=1, max_length=160)
    description: str = Field(min_length=1)
    city: str = Field(default="Ставрополь", max_length=120)
    distance_m: int = Field(gt=0)
    duration_min: int = Field(gt=0)
    published: bool = False
    stops: list[StopCreate] = Field(default_factory=list)


class RouteUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=160)
    description: str | None = Field(default=None, min_length=1)
    city: str | None = Field(default=None, max_length=120)
    distance_m: int | None = Field(default=None, gt=0)
    duration_min: int | None = Field(default=None, gt=0)
    published: bool | None = None


class MediaOut(BaseModel):
    id: str
    stop_id: str
    media_type: str
    filename: str
    size_bytes: int
    sha256: str
    url: str
    uploaded_at: datetime


class ManifestFile(BaseModel):
    stop_id: str
    kind: str
    url: str
    size_bytes: int
    sha256: str


class OfflineManifest(BaseModel):
    route_id: str
    version: int
    total_bytes: int
    files: list[ManifestFile]


class ProgressUpdate(BaseModel):
    device_id: str = Field(min_length=1, max_length=100)
    route_id: str = Field(min_length=1, max_length=100)
    completed_stop_ids: list[str] = Field(default_factory=list)
    last_stop_id: str | None = None


class ProgressOut(BaseModel):
    device_id: str
    route_id: str
    completed_stop_ids: list[str]
    last_stop_id: str | None
    updated_at: datetime


class LoginRequest(BaseModel):
    username: str
    password: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"


class UserRegistrationRequest(BaseModel):
    display_name: str = Field(min_length=1, max_length=200)
    username: str = Field(
        min_length=3,
        max_length=100,
        pattern=r"^[A-Za-z0-9][A-Za-z0-9._-]*$",
    )
    password: str = Field(min_length=8, max_length=72)

    @field_validator("display_name")
    @classmethod
    def normalize_display_name(cls, value: str) -> str:
        normalized = value.strip()
        if not normalized:
            raise ValueError("Display name cannot be blank")
        return normalized

    @field_validator("password")
    @classmethod
    def validate_password_bytes(cls, value: str) -> str:
        if len(value.encode("utf-8")) > 72:
            raise ValueError("Password cannot exceed 72 UTF-8 bytes")
        return value
