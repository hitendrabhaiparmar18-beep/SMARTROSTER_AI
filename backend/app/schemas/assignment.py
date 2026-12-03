from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field


class AssignmentCreate(BaseModel):
    employee_id: int = Field(gt=0)
    brand_id: int = Field(gt=0)
    process_id: int = Field(gt=0)
    pod_id: int | None = Field(default=None, gt=0)


class AssignmentUpdate(BaseModel):
    pod_id: int | None = None
    status: str | None = None


class AssignmentResponse(BaseModel):
    id: int
    employee_id: int
    brand_id: int
    process_id: int
    pod_id: int | None
    status: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)