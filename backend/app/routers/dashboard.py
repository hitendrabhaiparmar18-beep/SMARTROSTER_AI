
from datetime import date

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from sqlalchemy import func

from app.database import get_db

from app.models.employee import Employee
from app.models.brand import Brand
from app.models.pod import Pod
from app.models.process import OperationalProcess
from app.models.assignment import ResourceAssignment
from app.models.leave_request import LeaveRequest
from app.models.roster_period import RosterPeriod
from app.models.roster_entry import RosterEntry

from app.routers.rosters import build_roster_conflicts


router = APIRouter(
    prefix="/dashboard",
    tags=["Dashboard"]
)


@router.get("/stats")
def get_dashboard_stats(db: Session = Depends(get_db)):

    # ==================================================
    # EMPLOYEE STATISTICS
    # ==================================================

    total_employees = db.query(
        func.count(Employee.id)
    ).scalar() or 0

    active_employees = db.query(
        func.count(Employee.id)
    ).filter(
        Employee.employment_status == "active"
    ).scalar() or 0

    unavailable_employees = db.query(
        func.count(Employee.id)
    ).filter(
        Employee.employment_status == "active",
        Employee.availability_status != "available"
    ).scalar() or 0

    available_employees = db.query(
        func.count(Employee.id)
    ).filter(
        Employee.employment_status == "active",
        Employee.availability_status == "available"
    ).scalar() or 0

    # ==================================================
    # BRAND STATISTICS
    # ==================================================

    total_brands = db.query(
        func.count(Brand.id)
    ).filter(
        Brand.client_status == "active"
    ).scalar() or 0

    # ==================================================
    # POD STATISTICS
    # ==================================================

    total_pods = db.query(
        func.count(Pod.id)
    ).filter(
        Pod.status == "active"
    ).scalar() or 0

    # ==================================================
    # PROCESS STATISTICS
    # ==================================================

    total_processes = db.query(
        func.count(OperationalProcess.id)
    ).filter(
        OperationalProcess.status == "active"
    ).scalar() or 0

    # ==================================================
    # RESOURCE ASSIGNMENT STATISTICS
    # ==================================================

    total_assignments = db.query(
        func.count(ResourceAssignment.id)
    ).scalar() or 0

    active_assignments = db.query(
        func.count(ResourceAssignment.id)
    ).filter(
        ResourceAssignment.status == "active"
    ).scalar() or 0

    # ==================================================
    # LEAVE STATISTICS
    # ==================================================

    pending_leaves = db.query(
        func.count(LeaveRequest.id)
    ).filter(
        LeaveRequest.status == "pending",
        LeaveRequest.is_active == True
    ).scalar() or 0

    approved_leaves = db.query(
        func.count(LeaveRequest.id)
    ).filter(
        LeaveRequest.status == "approved",
        LeaveRequest.is_active == True
    ).scalar() or 0

    # ==================================================
    # ROSTER STATISTICS
    # ==================================================

    total_rosters = db.query(
        func.count(RosterPeriod.id)
    ).scalar() or 0

    generated_rosters = db.query(
        func.count(RosterPeriod.id)
    ).filter(
        RosterPeriod.status == "generated"
    ).scalar() or 0

    validated_rosters = db.query(
        func.count(RosterPeriod.id)
    ).filter(
        RosterPeriod.status == "validated"
    ).scalar() or 0

    pending_approval_rosters = db.query(
        func.count(RosterPeriod.id)
    ).filter(
        RosterPeriod.status == "pending_approval"
    ).scalar() or 0

    published_rosters = db.query(
        func.count(RosterPeriod.id)
    ).filter(
        RosterPeriod.status == "published"
    ).scalar() or 0

    # ==================================================
    # CURRENT MONTH ROSTER
    # ==================================================

    today = date.today()

    current_roster = db.query(RosterPeriod).filter(
        RosterPeriod.month == today.month,
        RosterPeriod.year == today.year
    ).first()

    current_month_roster_status = (
        current_roster.status
        if current_roster
        else "not_generated"
    )

    current_roster_assignments = 0
    coverage_percentage = None
    critical_coverage_gaps = 0
    total_roster_conflicts = 0

    if current_roster:

        current_roster_assignments = db.query(
            func.count(RosterEntry.id)
        ).filter(
            RosterEntry.roster_period_id == current_roster.id
        ).scalar() or 0

        # Calculate roster conflicts
        conflicts = build_roster_conflicts(
            current_roster.id,
            db
        )

        critical_conflicts = [
            item for item in conflicts
            if item.get("severity") == "Critical"
        ]

        total_roster_conflicts = len(conflicts)

        critical_coverage_gaps = sum(
            1
            for item in critical_conflicts
            if item.get("type") == "insufficient_staffing"
        )

        # Calculate coverage percentage using staffing gaps
        missing_staff = sum(
            max(
                0,
                int(item.get("required_staff", 0))
                - int(item.get("assigned_staff", 0))
            )
            for item in conflicts
            if item.get("type") == "insufficient_staffing"
        )

        expected_assignments = (
            current_roster_assignments + missing_staff
        )

        if expected_assignments > 0:
            coverage_percentage = round(
                (
                    current_roster_assignments
                    / expected_assignments
                ) * 100,
                2
            )

    # ==================================================
    # FINAL DASHBOARD RESPONSE
    # ==================================================

    return {
        "status": "success",

        "dashboard": {

            # Employee
            "total_employees": total_employees,
            "active_employees": active_employees,
            "available_employees": available_employees,
            "unavailable_employees": unavailable_employees,

            # Brand
            "total_active_brands": total_brands,

            # Pod
            "total_active_pods": total_pods,

            # Process
            "total_active_processes": total_processes,

            # Assignments
            "total_assignments": total_assignments,
            "active_assignments": active_assignments,

            # Leaves
            "pending_leave_requests": pending_leaves,
            "approved_leave_requests": approved_leaves,

            # Rosters
            "total_rosters": total_rosters,
            "generated_rosters": generated_rosters,
            "validated_rosters": validated_rosters,
            "pending_approval_rosters": pending_approval_rosters,
            "published_rosters": published_rosters,

            # Current Month
            "current_month": today.month,
            "current_year": today.year,
            "current_month_roster_status": current_month_roster_status,
            "current_roster_assignments": current_roster_assignments,

            # Coverage
            "coverage_percentage": coverage_percentage,
            "critical_coverage_gaps": critical_coverage_gaps,
            "total_roster_conflicts": total_roster_conflicts
        }
    }
