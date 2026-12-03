from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field


class PodCreate(BaseModel):
    pod_id: str
    pod_name: str
    description: str | None = None
    assigned_employees: list[int] = Field(default_factory=list)
    assigned_brands: list[int] = Field(default_factory=list)
    status: str = "active"


class PodUpdate(BaseModel):
    pod_name: str | None = None
    description: str | None = None
    assigned_employees: list[int] | None = None
    assigned_brands: list[int] | None = None
    status: str | None = None


class PodResponse(BaseModel):
    id: int
    pod_id: str
    pod_name: str
    description: str | None
    assigned_employees: list
    assigned_brands: list
    status: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)