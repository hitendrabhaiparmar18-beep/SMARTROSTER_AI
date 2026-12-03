
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.leave_request import LeaveRequest
from app.models.employee import Employee
from app.schemas.leave_request import (
    LeaveRequestCreate,
    LeaveRequestUpdate,
    LeaveRequestResponse
)

router = APIRouter(
    prefix="/leave-requests",
    tags=["Leave Management"]
)


VALID_LEAVE_TYPES = {
    "casual", "sick", "emergency", "earned", "unpaid", "other"
}

VALID_LEAVE_STATUSES = {
    "pending", "approved", "rejected"
}


@router.post(
    "/",
    response_model=LeaveRequestResponse,
    status_code=status.HTTP_201_CREATED
)
def create_leave_request(
    leave_data: LeaveRequestCreate,
    db: Session = Depends(get_db)
):
    employee = db.query(Employee).filter(
        Employee.id == leave_data.employee_id
    ).first()

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Active employee not found"
        )

    leave = LeaveRequest(**leave_data.model_dump())

    db.add(leave)
    db.commit()
    db.refresh(leave)

    return leave


@router.get("/", response_model=list[LeaveRequestResponse])
def get_leave_requests(
    db: Session = Depends(get_db)
):
    return db.query(LeaveRequest).order_by(
        LeaveRequest.start_date
    ).all()


@router.get("/{leave_id}", response_model=LeaveRequestResponse)
def get_leave_request(
    leave_id: int,
    db: Session = Depends(get_db)
):
    leave = db.query(LeaveRequest).filter(
        LeaveRequest.id == leave_id
    ).first()

    if not leave:
        raise HTTPException(
            status_code=404,
            detail="Leave request not found"
        )

    return leave


@router.put("/{leave_id}", response_model=LeaveRequestResponse)
def update_leave_request(
    leave_id: int,
    leave_data: LeaveRequestUpdate,
    db: Session = Depends(get_db)
):
    leave = db.query(LeaveRequest).filter(
        LeaveRequest.id == leave_id
    ).first()

    if not leave:
        raise HTTPException(
            status_code=404,
            detail="Leave request not found"
        )

    update_data = leave_data.model_dump(exclude_unset=True)

    new_start = update_data.get("start_date", leave.start_date)
    new_end = update_data.get("end_date", leave.end_date)

    if new_end < new_start:
        raise HTTPException(
            status_code=422,
            detail="End date cannot be before start date"
        )

    if "leave_type" in update_data and update_data["leave_type"] is not None:
        leave_type = update_data["leave_type"].lower()

        if leave_type not in VALID_LEAVE_TYPES:
            raise HTTPException(
                status_code=422,
                detail="Invalid leave type"
            )

        update_data["leave_type"] = leave_type

    if "status" in update_data and update_data["status"] is not None:
        leave_status = update_data["status"].lower()

        if leave_status not in VALID_LEAVE_STATUSES:
            raise HTTPException(
                status_code=422,
                detail="Invalid leave status"
            )

        update_data["status"] = leave_status

    for key, value in update_data.items():
        setattr(leave, key, value)

    db.commit()
    db.refresh(leave)

    return leave


@router.delete("/{leave_id}")
def delete_leave_request(
    leave_id: int,
    db: Session = Depends(get_db)
):
    leave = db.query(LeaveRequest).filter(
        LeaveRequest.id == leave_id
    ).first()

    if not leave:
        raise HTTPException(
            status_code=404,
            detail="Leave request not found"
        )

    leave.is_active = False

    db.commit()

    return {
        "message": "Leave request deactivated successfully",
        "leave_id": leave_id
    }
