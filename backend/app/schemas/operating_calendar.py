
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator


class OperatingCalendarCreate(BaseModel):
    calendar_name: str = Field(min_length=2, max_length=150)

    brand_id: int | None = Field(default=None, gt=0)
    process_id: int | None = Field(default=None, gt=0)

    calendar_type: Literal["type_a", "type_b", "type_c"] = "type_a"

    working_weekdays: list[str] = Field(
        default_factory=lambda: [
            "Monday", "Tuesday", "Wednesday",
            "Thursday", "Friday", "Saturday", "Sunday"
        ]
    )

    public_holidays_working: bool = True

    date_exceptions: list[dict] = Field(default_factory=list)

    minimum_staffing: dict = Field(default_factory=dict)

    is_active: bool = True

    @model_validator(mode="after")
    def validate_target(self):
        if (self.brand_id is None) == (self.process_id is None):
            raise ValueError(
                "Provide exactly one of brand_id or process_id"
            )

        if self.calendar_type == "type_a":
            self.working_weekdays = [
                "Monday", "Tuesday", "Wednesday",
                "Thursday", "Friday", "Saturday", "Sunday"
            ]
            self.public_holidays_working = True

        elif self.calendar_type == "type_b":
            self.working_weekdays = [
                "Monday", "Tuesday", "Wednesday",
                "Thursday", "Friday", "Saturday", "Sunday"
            ]
            self.public_holidays_working = False

        elif self.calendar_type == "type_c":
            self.working_weekdays = [
                "Monday", "Tuesday", "Wednesday",
                "Thursday", "Friday", "Saturday"
            ]
            self.public_holidays_working = False

        return self


class OperatingCalendarUpdate(BaseModel):
    calendar_name: str | None = None
    calendar_type: Literal["type_a", "type_b", "type_c"] | None = None
    working_weekdays: list[str] | None = None
    public_holidays_working: bool | None = None
    date_exceptions: list[dict] | None = None
    minimum_staffing: dict | None = None
    is_active: bool | None = None


class OperatingCalendarResponse(BaseModel):
    id: int
    brand_id: int | None
    process_id: int | None
    calendar_name: str
    calendar_type: str
    working_weekdays: list
    public_holidays_working: bool
    date_exceptions: list
    minimum_staffing: dict
    is_active: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
