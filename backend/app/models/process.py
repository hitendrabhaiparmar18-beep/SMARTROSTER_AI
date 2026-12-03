
from datetime import datetime

from sqlalchemy import String, Integer, DateTime, JSON, Text, ForeignKey
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class OperationalProcess(Base):
    __tablename__ = "processes"

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    process_id: Mapped[str] = mapped_column(
        String(50), unique=True, nullable=False, index=True
    )

    process_name: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    description: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    brand_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("brands.id"), nullable=False
    )

    operating_rules: Mapped[dict | None] = mapped_column(
        JSON, nullable=True
    )

    minimum_required_staffing: Mapped[int] = mapped_column(
        Integer, default=1, nullable=False
    )

    status: Mapped[str] = mapped_column(
        String(20), default="active", nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )
