from datetime import date
from typing import Optional, Literal
from pydantic import BaseModel, ConfigDict


class CompOffCreate(BaseModel):
    employee_id: int
    earned_date: date
    comp_off_date: date
    reason: Optional[str] = None


class CompOffUpdate(BaseModel):
    earned_date: Optional[date] = None
    comp_off_date: Optional[date] = None
    status: Optional[Literal["pending", "approved", "rejected", "used"]] = None
    reason: Optional[str] = None


class CompOffResponse(BaseModel):
    id: int
    employee_id: int
    earned_date: date
    comp_off_date: date
    status: str
    reason: Optional[str] = None
    is_active: bool

    model_config = ConfigDict(from_attributes=True)