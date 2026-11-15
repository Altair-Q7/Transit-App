"""Validated request and response shapes. Keep transport concerns out of models."""
from datetime import datetime
from typing import Literal

from pydantic import AwareDatetime, BaseModel, ConfigDict, EmailStr, Field, field_validator


class OperatorSignup(BaseModel):
    invite_code: str | None = Field(default=None, max_length=200)
    name: str = Field(min_length=1, max_length=255)
    email: EmailStr
    password: str = Field(min_length=8, max_length=72)

    @field_validator("password")
    @classmethod
    def bcrypt_length(cls, value):
        if len(value.encode()) > 72:
            raise ValueError("Password must be at most 72 UTF-8 bytes")
        return value


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"
    role: str


class CrewLogin(BaseModel):
    phone: str = Field(min_length=1, max_length=32)
    password: str = Field(min_length=1, max_length=72)


class CrewCreate(BaseModel):
    name: str = Field(min_length=1, max_length=255)
    phone: str = Field(min_length=5, max_length=32)
    password: str = Field(min_length=8, max_length=72)
    role: Literal["driver", "conductor"] = "driver"

    @field_validator("password")
    @classmethod
    def bcrypt_length(cls, value):
        if len(value.encode()) > 72:
            raise ValueError("Password must be at most 72 UTF-8 bytes")
        return value


class BusCreate(BaseModel):
    registration_number: str = Field(min_length=1, max_length=32)
    capacity: int = Field(default=45, ge=1, le=200)


class BusOut(BaseModel):
    id: int
    registration_number: str
    capacity: int
    active: bool
    model_config = ConfigDict(from_attributes=True)


class StopCreate(BaseModel):
    name: str = Field(min_length=1, max_length=255)
    sequence: int = Field(ge=0)
    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)


class StopOut(StopCreate):
    id: int
    model_config = ConfigDict(from_attributes=True)


class RouteCreate(BaseModel):
    name: str = Field(min_length=1, max_length=255)
    origin: str = Field(min_length=1, max_length=255)
    destination: str = Field(min_length=1, max_length=255)
    shape: list[list[float]] = Field(default_factory=list, max_length=10000)
    stops: list[StopCreate] = Field(default_factory=list, min_length=2, max_length=500)

    @field_validator("shape")
    @classmethod
    def valid_shape(cls, value):
        if value and len(value) < 2:
            raise ValueError("A route shape needs at least two coordinates")
        if any(len(p) != 2 or not -180 <= p[0] <= 180 or not -90 <= p[1] <= 90 for p in value):
            raise ValueError("Shape coordinates must be [longitude, latitude]")
        return value

    @field_validator("stops")
    @classmethod
    def unique_sequences(cls, value):
        if len({s.sequence for s in value}) != len(value):
            raise ValueError("Stop sequences must be unique within a route")
        return value


class RouteOut(BaseModel):
    id: int
    name: str
    origin: str
    destination: str
    shape: list[list[float]] = Field(default_factory=list)
    is_sample: bool = False
    stops: list[StopOut] = Field(default_factory=list)
    model_config = ConfigDict(from_attributes=True)


class TripStart(BaseModel):
    bus_id: int = Field(gt=0)
    route_id: int = Field(gt=0)


class GpsPing(BaseModel):
    trip_id: int = Field(gt=0)
    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)
    speed_kmh: float | None = Field(default=None, ge=0, le=200, allow_inf_nan=False)
    captured_at: AwareDatetime
    event_id: str = Field(min_length=1, max_length=100, pattern=r"^[A-Za-z0-9_.:-]+$")


class TripOut(BaseModel):
    id: int
    bus_id: int
    route_id: int
    status: str
    started_at: datetime | None
    ended_at: datetime | None
    model_config = ConfigDict(from_attributes=True)


class EtaResponse(BaseModel):
    trip_id: int
    stop_id: int
    bus_registration: str
    route_name: str
    eta_minutes: float | None
    distance_km: float | None
    confidence: str
    status: str
    captured_at: datetime | None


class IncidentReport(BaseModel):
    trip_id: int = Field(gt=0)
    type: Literal["breakdown", "traffic", "emergency"]
    note: str | None = Field(default=None, max_length=2000)


class IncidentUpdate(BaseModel):
    work_status: Literal["reported", "in_progress", "resolved"]


class BusUpdate(BaseModel):
    registration_number: str | None = Field(default=None, min_length=1, max_length=32)
    capacity: int | None = Field(default=None, ge=1, le=200)
    active: bool | None = None


class CrewUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=255)
    phone: str | None = Field(default=None, min_length=5, max_length=32)
    password: str | None = Field(default=None, min_length=8, max_length=72)
    role: Literal["driver", "conductor"] | None = None
