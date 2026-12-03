from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.database import get_db
from app.models.operating_calendar import OperatingCalendar
from app.models.brand import Brand
from app.models.process import OperationalProcess
from app.schemas.operating_calendar import (
    OperatingCalendarCreate,
    OperatingCalendarUpdate,
    OperatingCalendarResponse
)

router = APIRouter(
    prefix="/operating-calendars",
    tags=["Operating Calendar Management"]
)


def validate_target(data, db):
    if data.brand_id is not None:
        brand = db.query(Brand).filter(
            Brand.id == data.brand_id
        ).first()

        if not brand or brand.client_status != "active":
            raise HTTPException(
                status_code=400,
                detail="Brand not found or inactive"
            )

    if data.process_id is not None:
        process = db.query(OperationalProcess).filter(
            OperationalProcess.id == data.process_id
        ).first()

        if not process or process.status != "active":
            raise HTTPException(
                status_code=400,
                detail="Process not found or inactive"
            )


@router.post("/", response_model=OperatingCalendarResponse, status_code=201)
def create_calendar(data: OperatingCalendarCreate, db: Session = Depends(get_db)):
    validate_target(data, db)

    if data.brand_id is not None:
        existing = db.query(OperatingCalendar).filter(
            OperatingCalendar.brand_id == data.brand_id
        ).first()
    else:
        existing = db.query(OperatingCalendar).filter(
            OperatingCalendar.process_id == data.process_id
        ).first()

    if existing:
        raise HTTPException(
            status_code=409,
            detail="Operating calendar already exists for this target"
        )

    calendar = OperatingCalendar(**data.model_dump())
    db.add(calendar)

    try:
        db.commit()
        db.refresh(calendar)
        return calendar
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="Operating calendar already exists"
        )


@router.get("/", response_model=list[OperatingCalendarResponse])
def get_calendars(db: Session = Depends(get_db)):
    return db.query(OperatingCalendar).all()


@router.get("/{calendar_id}", response_model=OperatingCalendarResponse)
def get_calendar(calendar_id: int, db: Session = Depends(get_db)):
    calendar = db.query(OperatingCalendar).filter(
        OperatingCalendar.id == calendar_id
    ).first()

    if not calendar:
        raise HTTPException(status_code=404, detail="Calendar not found")

    return calendar


@router.put("/{calendar_id}", response_model=OperatingCalendarResponse)
def update_calendar(
    calendar_id: int,
    data: OperatingCalendarUpdate,
    db: Session = Depends(get_db)
):
    calendar = db.query(OperatingCalendar).filter(
        OperatingCalendar.id == calendar_id
    ).first()

    if not calendar:
        raise HTTPException(status_code=404, detail="Calendar not found")

    update_data = data.model_dump(exclude_unset=True)

    if "calendar_type" in update_data:
        calendar_type = update_data["calendar_type"]

        if calendar_type == "type_a":
            update_data["working_weekdays"] = [
                "monday", "tuesday", "wednesday",
                "thursday", "friday", "saturday", "sunday"
            ]
            update_data["public_holidays_working"] = True

        elif calendar_type == "type_b":
            update_data["working_weekdays"] = [
                "monday", "tuesday", "wednesday",
                "thursday", "friday", "saturday", "sunday"
            ]
            update_data["public_holidays_working"] = False

        elif calendar_type == "type_c":
            update_data["working_weekdays"] = [
                "monday", "tuesday", "wednesday",
                "thursday", "friday", "saturday"
            ]
            update_data["public_holidays_working"] = False

    if "working_weekdays" in update_data:
        valid_days = {
            "monday", "tuesday", "wednesday",
            "thursday", "friday", "saturday", "sunday"
        }

        if not set(update_data["working_weekdays"]).issubset(valid_days):
            raise HTTPException(
                status_code=400,
                detail="Invalid weekday name"
            )

    for key, value in update_data.items():
        setattr(calendar, key, value)

    db.commit()
    db.refresh(calendar)

    return calendar


@router.delete("/{calendar_id}")
def delete_calendar(calendar_id: int, db: Session = Depends(get_db)):
    calendar = db.query(OperatingCalendar).filter(
        OperatingCalendar.id == calendar_id
    ).first()

    if not calendar:
        raise HTTPException(status_code=404, detail="Calendar not found")

    calendar.is_active = False
    db.commit()

    return {
        "message": "Operating calendar deactivated successfully"
    }