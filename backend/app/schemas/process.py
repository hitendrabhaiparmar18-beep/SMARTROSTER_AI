
from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field


class ProcessCreate(BaseModel):
    process_id: str = Field(min_length=1, max_length=50)
    process_name: str = Field(min_length=2, max_length=150)
    description: str | None = None
    brand_id: int
    operating_rules: dict | None = None
    minimum_required_staffing: int = Field(default=1, ge=1)
    status: str = "active"


class ProcessUpdate(BaseModel):
    process_name: str | None = None
    description: str | None = None
    brand_id: int | None = None
    operating_rules: dict | None = None
    minimum_required_staffing: int | None = Field(default=None, ge=1)
    status: str | None = None


class ProcessResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    process_id: str
    process_name: str
    description: str | None
    brand_id: int
    operating_rules: dict | None
    minimum_required_staffing: int
    status: str
    created_at: datetime
