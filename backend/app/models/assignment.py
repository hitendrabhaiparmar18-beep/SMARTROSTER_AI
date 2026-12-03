from datetime import datetime

from sqlalchemy import (
    Integer, String, DateTime,
    ForeignKey, UniqueConstraint
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class ResourceAssignment(Base):
    __tablename__ = "resource_assignments"

    __table_args__ = (
        UniqueConstraint(
            "employee_id",
            "brand_id",
            "process_id",
            name="uq_employee_brand_process"
        ),
    )

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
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

    pod_id: Mapped[int | None] = mapped_column(
        Integer, ForeignKey("pods.id"), nullable=True
    )

    status: Mapped[str] = mapped_column(
        String(20), default="active", nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )