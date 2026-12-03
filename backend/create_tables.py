from app.models import WeeklyOffRule
from app.database import Base, engine
from app.models import PublicHoliday
from app.models import LeaveRequest
from app.models import (
    Employee,
    Brand,
    OperationalProcess,
    Pod,
    ResourceAssignment,
    OperatingCalendar
)

print("Creating database tables...")

Base.metadata.create_all(bind=engine)

print("Tables created successfully!")
