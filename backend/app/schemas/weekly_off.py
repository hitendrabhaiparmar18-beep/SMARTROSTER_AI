
from datetime import date, datetime
from pydantic import BaseModel, ConfigDict, Field, model_validator


VALID_DAYS = {
    "monday", "tuesday", "wednesday",
    "thursday", "friday", "saturday", "sunday"
}


class WeeklyOffCreate(BaseModel):
    employee_id: int = Field(gt=0)
    weekly_off_days: list[str] = Field(min_length=1)
    frequency_per_month: int = Field(default=4, ge=1, le=7)
    preferred_days: list[str] = Field(default_factory=list)
    effective_from: date
    effective_to: date | None = None
    is_active: bool = True

    @model_validator(mode="after")
    def validate_days(self):
        days = [day.lower() for day in self.weekly_off_days]
        preferences = [day.lower() for day in self.preferred_days]

        if not set(days).issubset(VALID_DAYS):
            raise ValueError("Invalid weekly off day")

        if not set(preferences).issubset(VALID_DAYS):
            raise ValueError("Invalid preferred day")

        if self.effective_to and self.effective_to < self.effective_from:
            raise ValueError("End date cannot be before start date")

        self.weekly_off_days = days
        self.preferred_days = preferences

        return self


class WeeklyOffUpdate(BaseModel):
    weekly_off_days: list[str] | None = None
    frequency_per_month: int | None = Field(default=None, ge=1, le=7)
    preferred_days: list[str] | None = None
    effective_from: date | None = None
    effective_to: date | None = None
    is_active: bool | None = None


class WeeklyOffResponse(BaseModel):
    id: int
    employee_id: int
    weekly_off_days: list[str]
    frequency_per_month: int
    preferred_days: list[str]
    effective_from: date
    effective_to: date | None
    is_active: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
