
from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field


class BrandCreate(BaseModel):
    brand_id: str = Field(min_length=1, max_length=50)
    brand_name: str = Field(min_length=2, max_length=150)
    description: str | None = None
    client_status: str = "active"
    assigned_employees: list = []
    assigned_processes: list = []
    operating_calendar: dict | None = None
    minimum_staffing_requirements: dict | None = None


class BrandUpdate(BaseModel):
    brand_name: str | None = None
    description: str | None = None
    client_status: str | None = None
    assigned_employees: list | None = None
    assigned_processes: list | None = None
    operating_calendar: dict | None = None
    minimum_staffing_requirements: dict | None = None


class BrandResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    brand_id: str
    brand_name: str
    description: str | None
    client_status: str
    assigned_employees: list | None
    assigned_processes: list | None
    operating_calendar: dict | None
    minimum_staffing_requirements: dict | None
    created_at: datetime
