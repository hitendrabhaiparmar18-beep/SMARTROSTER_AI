
from datetime import datetime

from sqlalchemy import (
    Integer,
    String,
    DateTime,
    JSON,
    ForeignKey,
    Boolean,
    CheckConstraint,
    UniqueConstraint
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class OperatingCalendar(Base):
    __tablename__ = "operating_calendars"

    __table_args__ = (
        CheckConstraint(
            """
            (brand_id IS NOT NULL AND process_id IS NULL)
            OR
            (brand_id IS NULL AND process_id IS NOT NULL)
            """,
            name="check_calendar_target"
        ),
        UniqueConstraint("brand_id", name="uq_brand_calendar"),
        UniqueConstraint("process_id", name="uq_process_calendar"),
    )

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    brand_id: Mapped[int | None] = mapped_column(
        Integer, ForeignKey("brands.id"), nullable=True
    )

    process_id: Mapped[int | None] = mapped_column(
        Integer, ForeignKey("processes.id"), nullable=True
    )

    calendar_name: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    calendar_type: Mapped[str] = mapped_column(
        String(20), default="type_a", nullable=False
    )

    working_weekdays: Mapped[list] = mapped_column(
        JSON, default=list, nullable=False
    )

    public_holidays_working: Mapped[bool] = mapped_column(
        Boolean, default=True, nullable=False
    )

    date_exceptions: Mapped[list] = mapped_column(
        JSON, default=list, nullable=False
    )

    minimum_staffing: Mapped[dict] = mapped_column(
        JSON, default=dict, nullable=False
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean, default=True, nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )
