
from datetime import datetime

from sqlalchemy import String, Integer, DateTime, JSON, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class Brand(Base):
    __tablename__ = "brands"

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    brand_id: Mapped[str] = mapped_column(
        String(50), unique=True, nullable=False, index=True
    )

    brand_name: Mapped[str] = mapped_column(
        String(150), unique=True, nullable=False
    )

    description: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    client_status: Mapped[str] = mapped_column(
        String(30), default="active", nullable=False
    )

    assigned_employees: Mapped[list | None] = mapped_column(
        JSON, default=list
    )

    assigned_processes: Mapped[list | None] = mapped_column(
        JSON, default=list
    )

    operating_calendar: Mapped[dict | None] = mapped_column(
        JSON, nullable=True
    )

    minimum_staffing_requirements: Mapped[dict | None] = mapped_column(
        JSON, nullable=True
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )
