
from datetime import date, datetime

from sqlalchemy import String, Integer, Date, DateTime, JSON
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class Employee(Base):
    __tablename__ = "employees"

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    employee_id: Mapped[str] = mapped_column(
        String(50), unique=True, nullable=False, index=True
    )

    full_name: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    email: Mapped[str] = mapped_column(
        String(150), unique=True, nullable=False, index=True
    )

    contact_number: Mapped[str | None] = mapped_column(
        String(20), nullable=True
    )

    designation: Mapped[str] = mapped_column(
        String(100), nullable=False
    )

    pod_id: Mapped[int | None] = mapped_column(
        Integer, nullable=True
    )

    employment_status: Mapped[str] = mapped_column(
        String(20), default="active", nullable=False
    )

    joining_date: Mapped[date | None] = mapped_column(
        Date, nullable=True
    )

    weekly_off_config: Mapped[dict | list | None] = mapped_column(
        JSON, nullable=True
    )

    availability_status: Mapped[str] = mapped_column(
        String(30), default="available", nullable=False
    )

    max_daily_workload: Mapped[int] = mapped_column(
        Integer, default=1, nullable=False
    )

    assigned_brands: Mapped[list | None] = mapped_column(
        JSON, default=list
    )

    assigned_processes: Mapped[list | None] = mapped_column(
        JSON, default=list
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )
