
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.database import get_db
from app.models.assignment import ResourceAssignment
from app.models.employee import Employee
from app.models.brand import Brand
from app.models.process import OperationalProcess
from app.models.pod import Pod
from app.schemas.assignment import (
    AssignmentCreate,
    AssignmentUpdate,
    AssignmentResponse
)

router = APIRouter(
    prefix="/assignments",
    tags=["Resource Assignment Management"]
)


@router.post("/", response_model=AssignmentResponse, status_code=201)
def create_assignment(
    data: AssignmentCreate,
    db: Session = Depends(get_db)
):
    employee = db.query(Employee).filter(
        Employee.id == data.employee_id
    ).first()

    if not employee or employee.employment_status != "active":
        raise HTTPException(
            status_code=400,
            detail="Employee not found or inactive"
        )

    brand = db.query(Brand).filter(
        Brand.id == data.brand_id
    ).first()

    if not brand or brand.client_status != "active":
        raise HTTPException(
            status_code=400,
            detail="Brand not found or inactive"
        )

    process = db.query(OperationalProcess).filter(
        OperationalProcess.id == data.process_id
    ).first()

    if (
        not process
        or process.status != "active"
        or process.brand_id != data.brand_id
    ):
        raise HTTPException(
            status_code=400,
            detail="Process is inactive or does not belong to this brand"
        )

    if data.pod_id is not None:
        pod = db.query(Pod).filter(
            Pod.id == data.pod_id
        ).first()

        if not pod or pod.status != "active":
            raise HTTPException(
                status_code=400,
                detail="Pod not found or inactive"
            )

        if (
            employee.pod_id is not None
            and employee.pod_id != data.pod_id
        ):
            raise HTTPException(
                status_code=400,
                detail="Employee belongs to a different pod"
            )

    existing = db.query(ResourceAssignment).filter(
        ResourceAssignment.employee_id == data.employee_id,
        ResourceAssignment.brand_id == data.brand_id,
        ResourceAssignment.process_id == data.process_id
    ).first()

    if existing:
        raise HTTPException(
            status_code=409,
            detail="This assignment already exists"
        )

    assignment = ResourceAssignment(**data.model_dump())

    db.add(assignment)

    try:
        db.commit()
        db.refresh(assignment)
        return assignment
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="Duplicate or invalid assignment"
        )


@router.get("/", response_model=list[AssignmentResponse])
def get_assignments(
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db)
):
    return (
        db.query(ResourceAssignment)
        .offset(skip)
        .limit(limit)
        .all()
    )


@router.get("/{assignment_id}", response_model=AssignmentResponse)
def get_assignment(
    assignment_id: int,
    db: Session = Depends(get_db)
):
    assignment = db.query(ResourceAssignment).filter(
        ResourceAssignment.id == assignment_id
    ).first()

    if not assignment:
        raise HTTPException(
            status_code=404,
            detail="Assignment not found"
        )

    return assignment


@router.put("/{assignment_id}", response_model=AssignmentResponse)
def update_assignment(
    assignment_id: int,
    data: AssignmentUpdate,
    db: Session = Depends(get_db)
):
    assignment = db.query(ResourceAssignment).filter(
        ResourceAssignment.id == assignment_id
    ).first()

    if not assignment:
        raise HTTPException(
            status_code=404,
            detail="Assignment not found"
        )

    update_data = data.model_dump(exclude_unset=True)

    if "pod_id" in update_data and update_data["pod_id"] is not None:
        pod = db.query(Pod).filter(
            Pod.id == update_data["pod_id"]
        ).first()

        if not pod or pod.status != "active":
            raise HTTPException(
                status_code=400,
                detail="Pod not found or inactive"
            )

    if "status" in update_data:
        if update_data["status"] not in ["active", "inactive"]:
            raise HTTPException(
                status_code=400,
                detail="Status must be active or inactive"
            )

    for key, value in update_data.items():
        setattr(assignment, key, value)

    db.commit()
    db.refresh(assignment)

    return assignment


@router.delete("/{assignment_id}")
def deactivate_assignment(
    assignment_id: int,
    db: Session = Depends(get_db)
):
    assignment = db.query(ResourceAssignment).filter(
        ResourceAssignment.id == assignment_id
    ).first()

    if not assignment:
        raise HTTPException(
            status_code=404,
            detail="Assignment not found"
        )

    assignment.status = "inactive"
    db.commit()

    return {
        "message": "Assignment deactivated successfully",
        "assignment_id": assignment.id
    }
