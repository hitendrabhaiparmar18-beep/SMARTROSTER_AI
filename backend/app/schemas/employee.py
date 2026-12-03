
from datetime import date, datetime
from pydantic import BaseModel, EmailStr, ConfigDict, Field


class EmployeeCreate(BaseModel):
    employee_id: str = Field(min_length=1, max_length=50)
    full_name: str = Field(min_length=2, max_length=150)
    email: EmailStr
    contact_number: str | None = None
    designation: str
    pod_id: int | None = None
    employment_status: str = "active"
    joining_date: date | None = None
    weekly_off_config: dict | list | None = None
    availability_status: str = "available"
    max_daily_workload: int = Field(default=1, ge=1)
    assigned_brands: list = []
    assigned_processes: list = []


class EmployeeUpdate(BaseModel):
    full_name: str | None = None
    email: EmailStr | None = None
    contact_number: str | None = None
    designation: str | None = None
    pod_id: int | None = None
    employment_status: str | None = None
    joining_date: date | None = None
    weekly_off_config: dict | list | None = None
    availability_status: str | None = None
    max_daily_workload: int | None = Field(default=None, ge=1)
    assigned_brands: list | None = None
    assigned_processes: list | None = None


class EmployeeResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    employee_id: str
    full_name: str
    email: EmailStr
    contact_number: str | None
    designation: str
    pod_id: int | None
    employment_status: str
    joining_date: date | None
    weekly_off_config: dict | list | None
    availability_status: str
    max_daily_workload: int
    assigned_brands: list | None
    assigned_processes: list | None
    created_at: datetime
