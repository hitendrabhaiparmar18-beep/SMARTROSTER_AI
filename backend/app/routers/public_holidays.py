
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.public_holiday import PublicHoliday
from app.models.operating_calendar import OperatingCalendar
from app.schemas.public_holiday import (
    PublicHolidayCreate,
    PublicHolidayUpdate,
    PublicHolidayResponse
)

router = APIRouter(
    prefix="/public-holidays",
    tags=["Public Holiday Management"]
)


@router.post(
    "/",
    response_model=PublicHolidayResponse,
    status_code=status.HTTP_201_CREATED
)
def create_public_holiday(
    holiday: PublicHolidayCreate,
    db: Session = Depends(get_db)
):
    if holiday.calendar_id is not None:
        calendar = db.query(OperatingCalendar).filter(
            OperatingCalendar.id == holiday.calendar_id,
            OperatingCalendar.is_active == True
        ).first()

        if not calendar:
            raise HTTPException(
                status_code=404,
                detail="Active operating calendar not found"
            )

    existing = db.query(PublicHoliday).filter(
        PublicHoliday.holiday_name == holiday.holiday_name,
        PublicHoliday.holiday_date == holiday.holiday_date,
        PublicHoliday.location == holiday.location,
        PublicHoliday.calendar_id == holiday.calendar_id,
        PublicHoliday.is_active == True
    ).first()

    if existing:
        raise HTTPException(
            status_code=400,
            detail="This holiday already exists"
        )

    new_holiday = PublicHoliday(**holiday.model_dump())

    db.add(new_holiday)
    db.commit()
    db.refresh(new_holiday)

    return new_holiday


@router.get("/", response_model=list[PublicHolidayResponse])
def get_public_holidays(
    db: Session = Depends(get_db)
):
    return db.query(PublicHoliday).order_by(
        PublicHoliday.holiday_date
    ).all()


@router.get("/{holiday_id}", response_model=PublicHolidayResponse)
def get_public_holiday(
    holiday_id: int,
    db: Session = Depends(get_db)
):
    holiday = db.query(PublicHoliday).filter(
        PublicHoliday.id == holiday_id
    ).first()

    if not holiday:
        raise HTTPException(
            status_code=404,
            detail="Public holiday not found"
        )

    return holiday


@router.put("/{holiday_id}", response_model=PublicHolidayResponse)
def update_public_holiday(
    holiday_id: int,
    holiday_data: PublicHolidayUpdate,
    db: Session = Depends(get_db)
):
    holiday = db.query(PublicHoliday).filter(
        PublicHoliday.id == holiday_id
    ).first()

    if not holiday:
        raise HTTPException(
            status_code=404,
            detail="Public holiday not found"
        )

    update_data = holiday_data.model_dump(exclude_unset=True)

    if "calendar_id" in update_data and update_data["calendar_id"] is not None:
        calendar = db.query(OperatingCalendar).filter(
            OperatingCalendar.id == update_data["calendar_id"],
            OperatingCalendar.is_active == True
        ).first()

        if not calendar:
            raise HTTPException(
                status_code=404,
                detail="Active operating calendar not found"
            )

    if "holiday_type" in update_data and update_data["holiday_type"] is not None:
        holiday_type = update_data["holiday_type"].lower()

        if holiday_type not in {"public", "national", "regional", "company"}:
            raise HTTPException(
                status_code=422,
                detail="Invalid holiday type"
            )

        update_data["holiday_type"] = holiday_type

    for key, value in update_data.items():
        setattr(holiday, key, value)

    db.commit()
    db.refresh(holiday)

    return holiday


@router.delete("/{holiday_id}")
def delete_public_holiday(
    holiday_id: int,
    db: Session = Depends(get_db)
):
    holiday = db.query(PublicHoliday).filter(
        PublicHoliday.id == holiday_id
    ).first()

    if not holiday:
        raise HTTPException(
            status_code=404,
            detail="Public holiday not found"
        )

    holiday.is_active = False

    db.commit()

    return {
        "message": "Public holiday deactivated successfully",
        "holiday_id": holiday_id
    }
