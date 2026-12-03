
from datetime import date, datetime
from pydantic import BaseModel, ConfigDict, Field, model_validator


VALID_HOLIDAY_TYPES = {
    "public",
    "national",
    "regional",
    "company"
}


class PublicHolidayCreate(BaseModel):
    holiday_name: str = Field(min_length=2, max_length=150)
    holiday_date: date
    location: str | None = None
    calendar_id: int | None = Field(default=None, gt=0)
    holiday_type: str = "public"
    description: str | None = None
    is_active: bool = True

    @model_validator(mode="after")
    def validate_holiday(self):
        self.holiday_type = self.holiday_type.lower()

        if self.holiday_type not in VALID_HOLIDAY_TYPES:
            raise ValueError("Invalid holiday type")

        return self


class PublicHolidayUpdate(BaseModel):
    holiday_name: str | None = Field(default=None, min_length=2, max_length=150)
    holiday_date: date | None = None
    location: str | None = None
    calendar_id: int | None = Field(default=None, gt=0)
    holiday_type: str | None = None
    description: str | None = None
    is_active: bool | None = None


class PublicHolidayResponse(BaseModel):
    id: int
    holiday_name: str
    holiday_date: date
    location: str | None
    calendar_id: int | None
    holiday_type: str
    description: str | None
    is_active: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
