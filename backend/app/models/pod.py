from datetime import datetime

from sqlalchemy import String, Integer, DateTime, JSON, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class Pod(Base):
    __tablename__ = "pods"

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    pod_id: Mapped[str] = mapped_column(
        String(50), unique=True, nullable=False, index=True
    )

    pod_name: Mapped[str] = mapped_column(
        String(150), unique=True, nullable=False
    )

    description: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    assigned_employees: Mapped[list] = mapped_column(
        JSON, default=list, nullable=False
    )

    assigned_brands: Mapped[list] = mapped_column(
        JSON, default=list, nullable=False
    )

    status: Mapped[str] = mapped_column(
        String(20), default="active", nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )