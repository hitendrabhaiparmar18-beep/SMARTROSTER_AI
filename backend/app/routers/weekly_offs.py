
from datetime import date

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.database import get_db
from app.models.weekly_off import WeeklyOffRule
from app.models.employee import Employee
from app.schemas.weekly_off import (
    WeeklyOffCreate,
    WeeklyOffUpdate,
    WeeklyOffResponse
)

router = APIRouter(
    prefix="/weekly-offs",
    tags=["Weekly Off Management"]
)


@router.post("/", response_model=WeeklyOffResponse, status_code=201)
def create_weekly_off(
    data: WeeklyOffCreate,
    db: Session = Depends(get_db)
):
    employee = db.query(Employee).filter(
        Employee.id == data.employee_id
    ).first()

    if not employee or employee.employment_status != "active":
        raise HTTPException(
            status_code=404,
            detail="Active employee not found"
        )

    existing = db.query(WeeklyOffRule).filter(
        WeeklyOffRule.employee_id == data.employee_id
    ).first()

    if existing:
        raise HTTPException(
            status_code=409,
            detail="Weekly off rule already exists for this employee"
        )

    rule = WeeklyOffRule(**data.model_dump())
    db.add(rule)

    try:
        db.commit()
        db.refresh(rule)
        return rule
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="Weekly off rule already exists"
        )


@router.get("/", response_model=list[WeeklyOffResponse])
def get_weekly_offs(db: Session = Depends(get_db)):
    return db.query(WeeklyOffRule).all()


@router.get("/{rule_id}", response_model=WeeklyOffResponse)
def get_weekly_off(rule_id: int, db: Session = Depends(get_db)):
    rule = db.query(WeeklyOffRule).filter(
        WeeklyOffRule.id == rule_id
    ).first()

    if not rule:
        raise HTTPException(
            status_code=404,
            detail="Weekly off rule not found"
        )

    return rule


@router.put("/{rule_id}", response_model=WeeklyOffResponse)
def update_weekly_off(
    rule_id: int,
    data: WeeklyOffUpdate,
    db: Session = Depends(get_db)
):
    rule = db.query(WeeklyOffRule).filter(
        WeeklyOffRule.id == rule_id
    ).first()

    if not rule:
        raise HTTPException(
            status_code=404,
            detail="Weekly off rule not found"
        )

    update_data = data.model_dump(exclude_unset=True)

    if (
        update_data.get("effective_to") is not None
        and update_data["effective_to"] < rule.effective_from
    ):
        raise HTTPException(
            status_code=400,
            detail="End date cannot be before start date"
        )

    if "weekly_off_days" in update_data:
        days = [day.lower() for day in update_data["weekly_off_days"]]
        valid_days = {
            "monday", "tuesday", "wednesday",
            "thursday", "friday", "saturday", "sunday"
        }

        if not days or not set(days).issubset(valid_days):
            raise HTTPException(
                status_code=400,
                detail="Invalid weekly off days"
            )

        update_data["weekly_off_days"] = days

    if "preferred_days" in update_data:
        preferences = [day.lower() for day in update_data["preferred_days"]]
        valid_days = {
            "monday", "tuesday", "wednesday",
            "thursday", "friday", "saturday", "sunday"
        }

        if not set(preferences).issubset(valid_days):
            raise HTTPException(
                status_code=400,
                detail="Invalid preferred days"
            )

        update_data["preferred_days"] = preferences

    for key, value in update_data.items():
        setattr(rule, key, value)

    db.commit()
    db.refresh(rule)

    return rule


@router.delete("/{rule_id}")
def delete_weekly_off(rule_id: int, db: Session = Depends(get_db)):
    rule = db.query(WeeklyOffRule).filter(
        WeeklyOffRule.id == rule_id
    ).first()

    if not rule:
        raise HTTPException(
            status_code=404,
            detail="Weekly off rule not found"
        )

    rule.is_active = False
    db.commit()

    return {
        "message": "Weekly off rule deactivated successfully"
    }
