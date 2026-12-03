
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.database import get_db
from app.models.employee import Employee
from app.schemas.employee import (
    EmployeeCreate,
    EmployeeUpdate,
    EmployeeResponse
)
from app.core.auth import get_current_user, require_roles

router = APIRouter(
    prefix="/employees",
    tags=["Employee Management"]
)


# 1. CREATE EMPLOYEE
@router.post(
    "/",
    response_model=EmployeeResponse,
    status_code=status.HTTP_201_CREATED
)
def create_employee(
    employee: EmployeeCreate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    existing = db.query(Employee).filter(
        (Employee.employee_id == employee.employee_id) |
        (Employee.email == employee.email)
    ).first()

    if existing:
        raise HTTPException(
            status_code=409,
            detail="Employee ID or Email already exists"
        )

    new_employee = Employee(**employee.model_dump())

    try:
        db.add(new_employee)
        db.commit()
        db.refresh(new_employee)
        return new_employee

    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="Employee ID or Email already exists"
        )


# 2. GET ALL EMPLOYEES
@router.get("/", response_model=list[EmployeeResponse])
def get_employees(
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    if skip < 0 or limit < 1 or limit > 500:
        raise HTTPException(
            status_code=400,
            detail="Invalid pagination values"
        )

    return (
        db.query(Employee)
        .order_by(Employee.id)
        .offset(skip)
        .limit(limit)
        .all()
    )


# 3. GET EMPLOYEE BY ID
@router.get("/{employee_id}", response_model=EmployeeResponse)
def get_employee(
    employee_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    employee = db.query(Employee).filter(
        Employee.id == employee_id
    ).first()

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee not found"
        )

    # Employee can only view their own profile
    if current_user["role"] == "employee":
        if employee.email.lower() != current_user["email"].lower():
            raise HTTPException(
                status_code=403,
                detail="You can only access your own employee profile"
            )

    elif current_user["role"] not in ["admin", "manager"]:
        raise HTTPException(
            status_code=403,
            detail="You do not have permission to access this resource"
        )

    return employee


# 4. UPDATE EMPLOYEE
@router.put("/{employee_id}", response_model=EmployeeResponse)
def update_employee(
    employee_id: int,
    employee_data: EmployeeUpdate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    employee = db.query(Employee).filter(
        Employee.id == employee_id
    ).first()

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee not found"
        )

    update_data = employee_data.model_dump(exclude_unset=True)

    if "email" in update_data:
        existing_email = db.query(Employee).filter(
            Employee.email == update_data["email"],
            Employee.id != employee_id
        ).first()

        if existing_email:
            raise HTTPException(
                status_code=409,
                detail="Email already exists"
            )

    for key, value in update_data.items():
        setattr(employee, key, value)

    try:
        db.commit()
        db.refresh(employee)
        return employee

    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409,
            detail="Could not update employee due to duplicate data"
        )


# 5. DEACTIVATE EMPLOYEE
@router.delete("/{employee_id}")
def deactivate_employee(
    employee_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin"))
):
    employee = db.query(Employee).filter(
        Employee.id == employee_id
    ).first()

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee not found"
        )

    employee.employment_status = "inactive"

    try:
        db.commit()

        return {
            "message": "Employee deactivated successfully",
            "employee_id": employee.employee_id
        }

    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=500,
            detail="Could not deactivate employee"
        )
