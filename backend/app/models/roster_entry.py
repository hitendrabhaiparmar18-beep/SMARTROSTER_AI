from datetime import date, datetime

from sqlalchemy import (
    Integer, String, Date, DateTime,
    ForeignKey, UniqueConstraint
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class RosterEntry(Base):
    __tablename__ = "roster_entries"

    __table_args__ = (
        UniqueConstraint(
            "roster_period_id",
            "work_date",
            "employee_id",
            "process_id",
            name="uq_roster_employee_process_date"
        ),
    )

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    roster_period_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("roster_periods.id"), nullable=False
    )

    work_date: Mapped[date] = mapped_column(
        Date, nullable=False, index=True
    )

    employee_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("employees.id"), nullable=False
    )

    brand_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("brands.id"), nullable=False
    )

    process_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("processes.id"), nullable=False
    )

    status: Mapped[str] = mapped_column(
        String(30), default="assigned", nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )