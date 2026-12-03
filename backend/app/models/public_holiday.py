
from datetime import date, datetime

from sqlalchemy import (
    Integer, String, Date, DateTime, Boolean,
    ForeignKey, Text
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class PublicHoliday(Base):
    __tablename__ = "public_holidays"

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    holiday_name: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    holiday_date: Mapped[date] = mapped_column(
        Date, nullable=False, index=True
    )

    location: Mapped[str | None] = mapped_column(
        String(150), nullable=True
    )

    calendar_id: Mapped[int | None] = mapped_column(
        ForeignKey("operating_calendars.id"),
        nullable=True
    )

    holiday_type: Mapped[str] = mapped_column(
        String(50), default="public", nullable=False
    )

    description: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean, default=True, nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )
