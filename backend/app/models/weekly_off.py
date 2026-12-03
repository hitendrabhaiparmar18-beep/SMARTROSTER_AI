
from datetime import datetime, date

from sqlalchemy import (
    Integer,
    Date,
    DateTime,
    JSON,
    Boolean,
    ForeignKey,
    UniqueConstraint
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class WeeklyOffRule(Base):
    __tablename__ = "weekly_off_rules"

    __table_args__ = (
        UniqueConstraint(
            "employee_id",
            name="uq_weekly_off_employee"
        ),
    )

    id: Mapped[int] = mapped_column(
        Integer,
        primary_key=True,
        index=True
    )

    employee_id: Mapped[int] = mapped_column(
        Integer,
        ForeignKey("employees.id"),
        nullable=False
    )

    weekly_off_days: Mapped[list] = mapped_column(
        JSON,
        default=list,
        nullable=False
    )

    frequency_per_month: Mapped[int] = mapped_column(
        Integer,
        default=4,
        nullable=False
    )

    preferred_days: Mapped[list] = mapped_column(
        JSON,
        default=list,
        nullable=False
    )

    effective_from: Mapped[date] = mapped_column(
        Date,
        nullable=False
    )

    effective_to: Mapped[date | None] = mapped_column(
        Date,
        nullable=True
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime,
        default=datetime.utcnow
    )
