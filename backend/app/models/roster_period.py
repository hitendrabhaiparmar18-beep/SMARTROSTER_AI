from datetime import datetime

from sqlalchemy import (
    Integer, String, DateTime, UniqueConstraint
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class RosterPeriod(Base):
    __tablename__ = "roster_periods"

    __table_args__ = (
        UniqueConstraint("month", "year", name="uq_roster_month_year"),
    )

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, index=True
    )

    month: Mapped[int] = mapped_column(Integer, nullable=False)
    year: Mapped[int] = mapped_column(Integer, nullable=False)

    status: Mapped[str] = mapped_column(
        String(30), default="draft", nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime, default=datetime.utcnow
    )