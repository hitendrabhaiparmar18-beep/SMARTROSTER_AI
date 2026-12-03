from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.comp_off import CompOff
from app.models.employee import Employee
from app.schemas.comp_off import (
    CompOffCreate,
    CompOffUpdate,
    CompOffResponse
)

router = APIRouter(prefix="/comp-offs", tags=["Comp-Off Management"])


# CREATE
@router.post("/", response_model=CompOffResponse, status_code=201)
def create_comp_off(data: CompOffCreate, db: Session = Depends(get_db)):

    employee = db.query(Employee).filter(
        Employee.id == data.employee_id
    ).first()

    if not employee:
        raise HTTPException(status_code=404, detail="Employee not found")

    if employee.employment_status != "active":
        raise HTTPException(status_code=400, detail="Employee is not active")

    if data.earned_date > data.comp_off_date:
        raise HTTPException(
            status_code=400,
            detail="Earned date cannot be after comp-off date"
        )

    existing = db.query(CompOff).filter(
        CompOff.employee_id == data.employee_id,
        CompOff.comp_off_date == data.comp_off_date,
        CompOff.is_active == True
    ).first()

    if existing:
        raise HTTPException(
            status_code=400,
            detail="Comp-off already exists for this employee and date"
        )

    comp_off = CompOff(
        employee_id=data.employee_id,
        earned_date=data.earned_date,
        comp_off_date=data.comp_off_date,
        reason=data.reason,
        status="pending"
    )

    db.add(comp_off)
    db.commit()
    db.refresh(comp_off)

    return comp_off


# GET ALL
@router.get("/", response_model=list[CompOffResponse])
def get_comp_offs(
    employee_id: int = None,
    status: str = None,
    db: Session = Depends(get_db)
):
    query = db.query(CompOff).filter(CompOff.is_active == True)

    if employee_id is not None:
        query = query.filter(CompOff.employee_id == employee_id)

    if status is not None:
        query = query.filter(CompOff.status == status)

    return query.order_by(CompOff.id.desc()).all()


# GET SINGLE
@router.get("/{comp_off_id}", response_model=CompOffResponse)
def get_comp_off(comp_off_id: int, db: Session = Depends(get_db)):

    comp_off = db.query(CompOff).filter(
        CompOff.id == comp_off_id,
        CompOff.is_active == True
    ).first()

    if not comp_off:
        raise HTTPException(status_code=404, detail="Comp-off not found")

    return comp_off


# UPDATE
@router.put("/{comp_off_id}", response_model=CompOffResponse)
def update_comp_off(
    comp_off_id: int,
    data: CompOffUpdate,
    db: Session = Depends(get_db)
):

    comp_off = db.query(CompOff).filter(
        CompOff.id == comp_off_id,
        CompOff.is_active == True
    ).first()

    if not comp_off:
        raise HTTPException(status_code=404, detail="Comp-off not found")

    updates = data.model_dump(exclude_unset=True)

    new_earned_date = updates.get("earned_date", comp_off.earned_date)
    new_comp_off_date = updates.get("comp_off_date", comp_off.comp_off_date)

    if new_earned_date and new_comp_off_date and new_earned_date > new_comp_off_date:
        raise HTTPException(
            status_code=400,
            detail="Earned date cannot be after comp-off date"
        )

    if "status" in updates and updates["status"] == "approved":
        if comp_off.status == "used":
            raise HTTPException(
                status_code=400,
                detail="Used comp-off cannot be approved again"
            )

    for field, value in updates.items():
        setattr(comp_off, field, value)

    db.commit()
    db.refresh(comp_off)

    return comp_off


# DELETE (SOFT DELETE)
@router.delete("/{comp_off_id}")
def delete_comp_off(comp_off_id: int, db: Session = Depends(get_db)):

    comp_off = db.query(CompOff).filter(
        CompOff.id == comp_off_id,
        CompOff.is_active == True
    ).first()

    if not comp_off:
        raise HTTPException(status_code=404, detail="Comp-off not found")

    comp_off.is_active = False
    db.commit()

    return {"message": "Comp-off deleted successfully"}