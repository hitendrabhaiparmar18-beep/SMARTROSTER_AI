
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.database import get_db
from app.models.process import OperationalProcess
from app.models.brand import Brand
from app.schemas.process import (
    ProcessCreate,
    ProcessUpdate,
    ProcessResponse
)

router = APIRouter(
    prefix="/processes",
    tags=["Process Management"]
)


# CREATE PROCESS
@router.post("/", response_model=ProcessResponse, status_code=201)
def create_process(
    process_data: ProcessCreate,
    db: Session = Depends(get_db)
):
    existing = db.query(OperationalProcess).filter(
        OperationalProcess.process_id == process_data.process_id
    ).first()

    if existing:
        raise HTTPException(
            status_code=409,
            detail="Process ID already exists"
        )

    brand = db.query(Brand).filter(
        Brand.id == process_data.brand_id
    ).first()

    if not brand:
        raise HTTPException(
            status_code=404,
            detail="Assigned brand not found"
        )

    if brand.client_status != "active":
        raise HTTPException(
            status_code=400,
            detail="Cannot assign process to an inactive brand"
        )

    new_process = OperationalProcess(**process_data.model_dump())

    try:
        db.add(new_process)
        db.commit()
        db.refresh(new_process)
        return new_process
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="Could not create process"
        )


# GET ALL PROCESSES
@router.get("/", response_model=list[ProcessResponse])
def get_processes(db: Session = Depends(get_db)):
    return (
        db.query(OperationalProcess)
        .order_by(OperationalProcess.id)
        .all()
    )


# GET PROCESS BY ID
@router.get("/{process_id}", response_model=ProcessResponse)
def get_process(process_id: int, db: Session = Depends(get_db)):

    process = db.query(OperationalProcess).filter(
        OperationalProcess.id == process_id
    ).first()

    if not process:
        raise HTTPException(
            status_code=404,
            detail="Process not found"
        )

    return process


# UPDATE PROCESS
@router.put("/{process_id}", response_model=ProcessResponse)
def update_process(
    process_id: int,
    process_data: ProcessUpdate,
    db: Session = Depends(get_db)
):

    process = db.query(OperationalProcess).filter(
        OperationalProcess.id == process_id
    ).first()

    if not process:
        raise HTTPException(
            status_code=404,
            detail="Process not found"
        )

    update_data = process_data.model_dump(exclude_unset=True)

    if "brand_id" in update_data:
        brand = db.query(Brand).filter(
            Brand.id == update_data["brand_id"]
        ).first()

        if not brand:
            raise HTTPException(
                status_code=404,
                detail="Assigned brand not found"
            )

        if brand.client_status != "active":
            raise HTTPException(
                status_code=400,
                detail="Cannot assign process to an inactive brand"
            )

    for key, value in update_data.items():
        setattr(process, key, value)

    try:
        db.commit()
        db.refresh(process)
        return process
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=400,
            detail="Could not update process"
        )


# DEACTIVATE PROCESS
@router.delete("/{process_id}")
def deactivate_process(
    process_id: int,
    db: Session = Depends(get_db)
):

    process = db.query(OperationalProcess).filter(
        OperationalProcess.id == process_id
    ).first()

    if not process:
        raise HTTPException(
            status_code=404,
            detail="Process not found"
        )

    process.status = "inactive"
    db.commit()

    return {
        "message": "Process deactivated successfully",
        "process_id": process.process_id
    }
