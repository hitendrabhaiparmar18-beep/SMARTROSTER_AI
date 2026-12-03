from sqlalchemy import Column, Integer, String, Date, Text, Boolean, DateTime, ForeignKey
from sqlalchemy.sql import func

from app.database import Base


class CompOff(Base):
    __tablename__ = "comp_offs"

    id = Column(Integer, primary_key=True, index=True)

    employee_id = Column(
        Integer,
        ForeignKey("employees.id"),
        nullable=False
    )

    earned_date = Column(Date, nullable=False)
    comp_off_date = Column(Date, nullable=False)

    status = Column(String, default="pending", nullable=False)
    reason = Column(Text, nullable=True)

    is_active = Column(Boolean, default=True)

    created_at = Column(DateTime(timezone=True), server_default=func.now())