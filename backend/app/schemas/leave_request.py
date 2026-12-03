
from datetime import date, datetime
from pydantic import BaseModel, ConfigDict, Field, model_validator


VALID_LEAVE_TYPES = {
    "casual",
    "sick",
    "emergency",
    "earned",
    "unpaid",
    "other"
}

VALID_LEAVE_STATUSES = {
    "pending",
    "approved",
    "rejected"
}


class LeaveRequestCreate(BaseModel):
    employee_id: int = Field(gt=0)
    leave_type: str
    start_date: date
    end_date: date
    status: str = "pending"
    reason: str | None = None

    @model_validator(mode="after")
    def validate_leave(self):
        self.leave_type = self.leave_type.lower()
        self.status = self.status.lower()

        if self.leave_type not in VALID_LEAVE_TYPES:
            raise ValueError("Invalid leave type")

        if self.status not in VALID_LEAVE_STATUSES:
            raise ValueError("Invalid leave status")

        if self.end_date < self.start_date:
            raise ValueError("End date cannot be before start date")

        return self


class LeaveRequestUpdate(BaseModel):
    leave_type: str | None = None
    start_date: date | None = None
    end_date: date | None = None
    status: str | None = None
    reason: str | None = None
    is_active: bool | None = None


class LeaveRequestResponse(BaseModel):
    id: int
    employee_id: int
    leave_type: str
    start_date: date
    end_date: date
    status: str
    reason: str | None
    is_active: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
