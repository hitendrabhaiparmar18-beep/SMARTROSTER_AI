import calendar
from datetime import date

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session
from ortools.sat.python import cp_model

from app.database import get_db
from app.models.employee import Employee
from app.models.brand import Brand
from app.models.process import OperationalProcess
from app.models.assignment import ResourceAssignment
from app.models.operating_calendar import OperatingCalendar
from app.models.weekly_off import WeeklyOffRule
from app.models.public_holiday import PublicHoliday
from app.models.leave_request import LeaveRequest
from app.models.comp_off import CompOff
from app.models.roster_period import RosterPeriod
from app.models.roster_entry import RosterEntry
from app.models.audit_log import AuditLog
from app.core.auth import get_current_user, require_roles


router = APIRouter(prefix="/rosters", tags=["Roster Management"])


# ==================================================
# AUDIT HELPERS
# ==================================================

def _audit_actor(user):
    user = user or {}
    return {
        "user_id": str(user.get("id") or user.get("sub") or "unknown"),
        "email": user.get("email"),
        "role": user.get("role")
    }


def _add_audit(db, roster_id, action, entity_type, entity_id, details, user):
    actor = _audit_actor(user)

    db.add(AuditLog(
        roster_id=roster_id,
        action=action,
        entity_type=entity_type,
        entity_id=str(entity_id) if entity_id is not None else None,
        actor_user_id=actor["user_id"],
        actor_email=actor["email"],
        actor_role=actor["role"],
        details=details or {}
    ))


# ==================================================
# REQUEST SCHEMAS
# ==================================================

class RosterGenerateRequest(BaseModel):
    month: int = Field(ge=1, le=12)
    year: int = Field(ge=2026, le=2100)


class RosterStatusUpdateRequest(BaseModel):
    status: str


class ManualRosterEntryCreate(BaseModel):
    work_date: date
    employee_id: int
    brand_id: int
    process_id: int


class ManualRosterEntryUpdate(BaseModel):
    work_date: date | None = None
    employee_id: int | None = None
    brand_id: int | None = None
    process_id: int | None = None


class ImpactAnalysisRequest(BaseModel):
    proposed_employee_id: int = Field(gt=0)


# ==================================================
# COMMON HELPERS
# ==================================================

def get_roster_or_404(roster_id, db):
    roster = db.query(RosterPeriod).filter(
        RosterPeriod.id == roster_id
    ).first()

    if not roster:
        raise HTTPException(
            status_code=404,
            detail="Roster not found"
        )

    return roster


def is_calendar_working(day, calendar_obj, holidays):
    if not calendar_obj:
        return False

    for exception in (calendar_obj.date_exceptions or []):
        if exception.get("date") == day.isoformat():
            return bool(exception.get("is_working", True))

    weekday = day.strftime("%A").lower()

    working_days = [
        value.lower()
        for value in (calendar_obj.working_weekdays or [])
    ]

    if weekday not in working_days:
        return False

    if not calendar_obj.public_holidays_working:
        for holiday in holidays:
            if holiday.holiday_date == day:
                if (
                    holiday.calendar_id is None
                    or holiday.calendar_id == calendar_obj.id
                ):
                    return False

    return True


def employee_has_weekly_off(employee_id, day, weekly_map):
    rule = weekly_map.get(employee_id)

    if not rule:
        return False

    if rule.effective_from and day < rule.effective_from:
        return False

    if rule.effective_to and day > rule.effective_to:
        return False

    off_days = [
        value.lower()
        for value in (rule.weekly_off_days or [])
    ]

    return day.strftime("%A").lower() in off_days


# ==================================================
# ROSTER VALIDATION ENGINE
# ==================================================

def build_roster_conflicts(roster_id, db):
    conflicts = []

    roster = get_roster_or_404(roster_id, db)

    entries = db.query(RosterEntry).filter(
        RosterEntry.roster_period_id == roster_id
    ).all()

    if not entries:
        return [{
            "type": "empty_roster",
            "severity": "Critical",
            "description": "Roster has no assignments.",
            "suggested_resolution": "Generate roster or add assignments."
        }]

    employees = db.query(Employee).all()
    processes = db.query(OperationalProcess).all()
    brands = db.query(Brand).all()

    assignments = db.query(ResourceAssignment).filter(
        ResourceAssignment.status == "active"
    ).all()

    weekly_rules = db.query(WeeklyOffRule).filter(
        WeeklyOffRule.is_active == True
    ).all()

    leaves = db.query(LeaveRequest).filter(
        LeaveRequest.status == "approved",
        LeaveRequest.is_active == True
    ).all()

    comp_offs = db.query(CompOff).filter(
        CompOff.status == "approved",
        CompOff.is_active == True
    ).all()

    holidays = db.query(PublicHoliday).filter(
        PublicHoliday.is_active == True
    ).all()

    calendars = db.query(OperatingCalendar).filter(
        OperatingCalendar.is_active == True
    ).all()

    employee_map = {item.id: item for item in employees}
    process_map = {item.id: item for item in processes}
    brand_map = {item.id: item for item in brands}
    weekly_map = {item.employee_id: item for item in weekly_rules}

    assignment_set = {
        (item.employee_id, item.brand_id, item.process_id)
        for item in assignments
    }

    process_calendars = {}
    brand_calendars = {}

    for cal in calendars:
        if cal.process_id is not None:
            process_calendars[cal.process_id] = cal
        elif cal.brand_id is not None:
            brand_calendars[cal.brand_id] = cal

    daily_employee_count = {}
    process_daily_count = {}

    for entry in entries:
        day = entry.work_date
        employee = employee_map.get(entry.employee_id)
        process = process_map.get(entry.process_id)
        brand = brand_map.get(entry.brand_id)

        if not employee:
            conflicts.append({
                "type": "employee_not_found",
                "severity": "Critical",
                "date": day.isoformat(),
                "employee_id": entry.employee_id,
                "description": "Assigned employee does not exist.",
                "suggested_resolution": "Remove or replace the invalid employee."
            })
            continue

        if employee.employment_status != "active":
            conflicts.append({
                "type": "inactive_employee",
                "severity": "Critical",
                "date": day.isoformat(),
                "employee_id": employee.id,
                "description": "Inactive employee is assigned to roster.",
                "suggested_resolution": "Replace with an active employee."
            })

        if employee.availability_status != "available":
            conflicts.append({
                "type": "employee_unavailable",
                "severity": "Critical",
                "date": day.isoformat(),
                "employee_id": employee.id,
                "description": "Employee is not marked as available.",
                "suggested_resolution": "Assign an available employee."
            })

        if not process:
            conflicts.append({
                "type": "process_not_found",
                "severity": "Critical",
                "date": day.isoformat(),
                "process_id": entry.process_id,
                "description": "Assigned process does not exist.",
                "suggested_resolution": "Remove or replace the invalid process."
            })
            continue

        if process.status != "active":
            conflicts.append({
                "type": "inactive_process",
                "severity": "Critical",
                "date": day.isoformat(),
                "process_id": process.id,
                "description": "Inactive process has roster assignments.",
                "suggested_resolution": "Use an active process."
            })

        if not brand:
            conflicts.append({
                "type": "brand_not_found",
                "severity": "Critical",
                "date": day.isoformat(),
                "brand_id": entry.brand_id,
                "description": "Assigned brand does not exist.",
                "suggested_resolution": "Select a valid brand."
            })
        elif getattr(brand, "status", "active") != "active":
            conflicts.append({
                "type": "inactive_brand",
                "severity": "Critical",
                "date": day.isoformat(),
                "brand_id": brand.id,
                "description": "Inactive brand has roster assignments.",
                "suggested_resolution": "Use an active brand."
            })

        if (
            entry.employee_id,
            entry.brand_id,
            entry.process_id
        ) not in assignment_set:
            conflicts.append({
                "type": "employee_not_eligible",
                "severity": "Critical",
                "date": day.isoformat(),
                "employee_id": entry.employee_id,
                "brand_id": entry.brand_id,
                "process_id": entry.process_id,
                "description": "Employee has no active assignment for this brand and process.",
                "suggested_resolution": "Create a valid resource assignment or replace employee."
            })

        if employee_has_weekly_off(
            entry.employee_id,
            day,
            weekly_map
        ):
            conflicts.append({
                "type": "weekly_off_conflict",
                "severity": "Critical",
                "date": day.isoformat(),
                "employee_id": entry.employee_id,
                "description": "Employee is assigned on weekly off.",
                "suggested_resolution": "Replace employee or change the roster."
            })

        for leave in leaves:
            if (
                leave.employee_id == entry.employee_id
                and leave.start_date <= day <= leave.end_date
            ):
                conflicts.append({
                    "type": "leave_conflict",
                    "severity": "Critical",
                    "date": day.isoformat(),
                    "employee_id": entry.employee_id,
                    "description": "Employee is assigned during approved leave.",
                    "suggested_resolution": "Assign another available employee."
                })

        for comp in comp_offs:
            if (
                comp.employee_id == entry.employee_id
                and comp.comp_off_date == day
            ):
                conflicts.append({
                    "type": "comp_off_conflict",
                    "severity": "Critical",
                    "date": day.isoformat(),
                    "employee_id": entry.employee_id,
                    "description": "Employee is assigned on approved comp-off.",
                    "suggested_resolution": "Replace employee for this date."
                })

        employee_key = (entry.employee_id, day)
        daily_employee_count[employee_key] = (
            daily_employee_count.get(employee_key, 0) + 1
        )

        process_key = (entry.process_id, day)
        process_daily_count[process_key] = (
            process_daily_count.get(process_key, 0) + 1
        )

    # Daily workload validation
    for (employee_id, day), total in daily_employee_count.items():
        employee = employee_map.get(employee_id)

        if not employee:
            continue

        max_workload = int(
            getattr(employee, "max_daily_workload", 1) or 1
        )

        if total > max_workload:
            conflicts.append({
                "type": "workload_exceeded",
                "severity": "Critical",
                "date": day.isoformat(),
                "employee_id": employee_id,
                "assigned_workload": total,
                "maximum_workload": max_workload,
                "description": "Employee daily workload limit exceeded.",
                "suggested_resolution": "Redistribute assignments."
            })

    # Minimum staffing validation
    last_day_number = calendar.monthrange(
        roster.year,
        roster.month
    )[1]

    for process in processes:
        if process.status != "active":
            continue

        selected_calendar = (
            process_calendars.get(process.id)
            or brand_calendars.get(process.brand_id)
        )

        if not selected_calendar:
            conflicts.append({
                "type": "missing_calendar",
                "severity": "Warning",
                "process_id": process.id,
                "description": "No active process or brand calendar found.",
                "suggested_resolution": "Configure an operating calendar."
            })
            continue

        for day_number in range(1, last_day_number + 1):
            day = date(roster.year, roster.month, day_number)

            if not is_calendar_working(day, selected_calendar, holidays):
                continue

            required = int(
                process.minimum_required_staffing or 0
            )

            actual = process_daily_count.get(
                (process.id, day),
                0
            )

            if actual < required:
                conflicts.append({
                    "type": "insufficient_staffing",
                    "severity": "Critical",
                    "date": day.isoformat(),
                    "process_id": process.id,
                    "process_name": process.process_name,
                    "required_staff": required,
                    "assigned_staff": actual,
                    "description": "Minimum staffing requirement is not satisfied.",
                    "suggested_resolution": "Add eligible employees to this process."
                })

    return conflicts


# ==================================================
# GET ALL ROSTERS
# ==================================================

@router.get("/")
def get_all_rosters(
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    query = db.query(RosterPeriod)

    if current_user["role"] == "employee":
        employee = db.query(Employee).filter(
            Employee.email == current_user["email"]
        ).first()

        if not employee:
            return {
                "status": "success",
                "total": 0,
                "rosters": []
            }

        query = query.join(
            RosterEntry,
            RosterEntry.roster_period_id == RosterPeriod.id
        ).filter(
            RosterEntry.employee_id == employee.id
        ).distinct()

    elif current_user["role"] not in ["admin", "manager"]:
        raise HTTPException(
            status_code=403,
            detail="Access denied."
        )

    rosters = query.order_by(
        RosterPeriod.year.desc(),
        RosterPeriod.month.desc()
    ).all()

    return {
        "status": "success",
        "total": len(rosters),
        "rosters": [
            {
                "id": roster.id,
                "month": roster.month,
                "year": roster.year,
                "status": roster.status,
                "created_at": roster.created_at
            }
            for roster in rosters
        ]
    }


# ==================================================
# GENERATE MONTHLY ROSTER
# ==================================================

@router.post("/generate")
def generate_monthly_roster(
    data: RosterGenerateRequest,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    existing_roster = db.query(RosterPeriod).filter(
        RosterPeriod.month == data.month,
        RosterPeriod.year == data.year
    ).first()

    if existing_roster:
        raise HTTPException(
            status_code=409,
            detail="Roster already exists for this month."
        )

    employees = db.query(Employee).filter(
        Employee.employment_status == "active",
        Employee.availability_status == "available"
    ).all()

    processes = db.query(OperationalProcess).filter(
        OperationalProcess.status == "active"
    ).all()

    if not employees:
        raise HTTPException(
            status_code=400,
            detail="No available active employees."
        )

    if not processes:
        raise HTTPException(
            status_code=400,
            detail="No active processes found."
        )

    assignments = db.query(ResourceAssignment).filter(
        ResourceAssignment.status == "active"
    ).all()

    calendars = db.query(OperatingCalendar).filter(
        OperatingCalendar.is_active == True
    ).all()

    weekly_rules = db.query(WeeklyOffRule).filter(
        WeeklyOffRule.is_active == True
    ).all()

    holidays = db.query(PublicHoliday).filter(
        PublicHoliday.is_active == True
    ).all()

    approved_leaves = db.query(LeaveRequest).filter(
        LeaveRequest.status == "approved",
        LeaveRequest.is_active == True
    ).all()

    approved_comp_offs = db.query(CompOff).filter(
        CompOff.status == "approved",
        CompOff.is_active == True
    ).all()

    employee_map = {e.id: e for e in employees}
    weekly_map = {w.employee_id: w for w in weekly_rules}

    dates = [
        date(data.year, data.month, day)
        for day in range(
            1,
            calendar.monthrange(data.year, data.month)[1] + 1
        )
    ]

    eligible_map = {
        process.id: set()
        for process in processes
    }

    for assignment in assignments:
        if assignment.employee_id in employee_map:
            if assignment.process_id in eligible_map:
                eligible_map[assignment.process_id].add(
                    assignment.employee_id
                )

    process_calendars = {}
    brand_calendars = {}

    for cal in calendars:
        if cal.process_id is not None:
            process_calendars[cal.process_id] = cal
        elif cal.brand_id is not None:
            brand_calendars[cal.brand_id] = cal

    tasks = []
    conflicts = []

    for process in processes:
        selected_calendar = (
            process_calendars.get(process.id)
            or brand_calendars.get(process.brand_id)
        )

        if not selected_calendar:
            conflicts.append({
                "type": "missing_calendar",
                "process_id": process.id,
                "process_name": process.process_name,
                "message": "No active process or brand calendar found."
            })
            continue

        for day in dates:
            if not is_calendar_working(day, selected_calendar, holidays):
                continue

            eligible_today = []

            for employee_id in eligible_map[process.id]:
                if employee_has_weekly_off(
                    employee_id,
                    day,
                    weekly_map
                ):
                    continue

                on_leave = any(
                    leave.employee_id == employee_id
                    and leave.start_date <= day <= leave.end_date
                    for leave in approved_leaves
                )

                if on_leave:
                    continue

                on_comp_off = any(
                    comp.employee_id == employee_id
                    and comp.comp_off_date == day
                    for comp in approved_comp_offs
                )

                if on_comp_off:
                    continue

                eligible_today.append(employee_id)

            required_staff = int(
                process.minimum_required_staffing or 0
            )

            if len(eligible_today) < required_staff:
                conflicts.append({
                    "type": "insufficient_staffing",
                    "date": day.isoformat(),
                    "process_id": process.id,
                    "process_name": process.process_name,
                    "required_staff": required_staff,
                    "available_staff": len(eligible_today)
                })
                continue

            tasks.append({
                "date": day,
                "process_id": process.id,
                "brand_id": process.brand_id,
                "required_staff": required_staff,
                "eligible_employees": eligible_today
            })

    if conflicts:
        return {
            "status": "failed",
            "message": "Roster cannot be generated because mandatory requirements are not satisfied.",
            "total_conflicts": len(conflicts),
            "conflicts": conflicts
        }

    model = cp_model.CpModel()
    decision_vars = {}
    employee_load = {
        employee.id: []
        for employee in employees
    }

    for task_index, task in enumerate(tasks):
        task_vars = []

        for employee_id in task["eligible_employees"]:
            variable = model.NewBoolVar(
                f"assign_{task_index}_{employee_id}"
            )

            decision_vars[(task_index, employee_id)] = variable
            task_vars.append(variable)
            employee_load[employee_id].append(variable)

        model.Add(
            sum(task_vars) == task["required_staff"]
        )

    for employee in employees:
        max_workload = int(
            getattr(employee, "max_daily_workload", 1) or 1
        )

        for day in dates:
            daily_vars = [
                decision_vars[(task_index, employee.id)]
                for task_index, task in enumerate(tasks)
                if task["date"] == day
                and (task_index, employee.id) in decision_vars
            ]

            if daily_vars:
                model.Add(
                    sum(daily_vars) <= max_workload
                )

    max_load = model.NewIntVar(
        0,
        max(1, len(tasks) * 7),
        "maximum_employee_load"
    )

    for employee in employees:
        if employee_load[employee.id]:
            model.Add(
                sum(employee_load[employee.id]) <= max_load
            )

    model.Minimize(max_load)

    solver = cp_model.CpSolver()
    solver.parameters.max_time_in_seconds = 20

    result = solver.Solve(model)

    if result not in (cp_model.OPTIMAL, cp_model.FEASIBLE):
        raise HTTPException(
            status_code=409,
            detail="No valid roster found. Review employee availability and workload."
        )

    roster = RosterPeriod(
        month=data.month,
        year=data.year,
        status="generated"
    )

    try:
        db.add(roster)
        db.flush()

        saved_entries = []

        for task_index, task in enumerate(tasks):
            for employee_id in task["eligible_employees"]:
                variable = decision_vars[(task_index, employee_id)]

                if solver.Value(variable) == 1:
                    entry = RosterEntry(
                        roster_period_id=roster.id,
                        work_date=task["date"],
                        employee_id=employee_id,
                        brand_id=task["brand_id"],
                        process_id=task["process_id"],
                        status="assigned"
                    )

                    db.add(entry)

                    saved_entries.append({
                        "date": task["date"].isoformat(),
                        "employee_id": employee_id,
                        "brand_id": task["brand_id"],
                        "process_id": task["process_id"]
                    })

        _add_audit(
            db,
            roster.id,
            "roster_generated",
            "roster",
            roster.id,
            {
                "month": data.month,
                "year": data.year,
                "total_assignments": len(saved_entries),
                "new_status": roster.status
            },
            current_user
        )

        db.commit()
        db.refresh(roster)

    except Exception:
        db.rollback()
        raise HTTPException(
            status_code=500,
            detail="Failed to save generated roster."
        )

    return {
        "status": "success",
        "message": "Monthly roster generated successfully.",
        "roster_id": roster.id,
        "month": data.month,
        "year": data.year,
        "roster_status": roster.status,
        "total_assignments": len(saved_entries),
        "assignments": saved_entries
    }


# ==================================================
# GET ROSTER DETAILS
# ==================================================

@router.get("/{roster_id}")
def get_roster(
    roster_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    roster = get_roster_or_404(roster_id, db)

    entries_query = db.query(RosterEntry).filter(
        RosterEntry.roster_period_id == roster_id
    )

    if current_user["role"] == "employee":
        employee = db.query(Employee).filter(
            Employee.email == current_user["email"]
        ).first()

        if not employee:
            raise HTTPException(
                status_code=403,
                detail="Employee profile not found."
            )

        entries_query = entries_query.filter(
            RosterEntry.employee_id == employee.id
        )

    elif current_user["role"] not in ["admin", "manager"]:
        raise HTTPException(
            status_code=403,
            detail="Access denied."
        )

    entries = entries_query.all()

    if current_user["role"] == "employee" and not entries:
        raise HTTPException(
            status_code=403,
            detail="You do not have access to this roster."
        )

    return {
        "roster_id": roster.id,
        "month": roster.month,
        "year": roster.year,
        "status": roster.status,
        "total_assignments": len(entries),
        "entries": [
            {
                "id": entry.id,
                "date": entry.work_date,
                "employee_id": entry.employee_id,
                "brand_id": entry.brand_id,
                "process_id": entry.process_id,
                "status": entry.status
            }
            for entry in entries
        ]
    }


# ==================================================
# VALIDATE ROSTER
# ==================================================

@router.post("/{roster_id}/validate")
def validate_roster(
    roster_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    roster = get_roster_or_404(roster_id, db)

    if roster.status == "published":
        raise HTTPException(
            status_code=400,
            detail="Published roster cannot be validated again."
        )

    old_status = roster.status
    conflicts = build_roster_conflicts(roster_id, db)

    critical_conflicts = [
        item for item in conflicts
        if item.get("severity") == "Critical"
    ]

    if critical_conflicts:
        return {
            "status": "failed",
            "message": "Roster validation failed. Critical conflicts found.",
            "roster_id": roster_id,
            "total_conflicts": len(conflicts),
            "critical_conflicts": len(critical_conflicts),
            "conflicts": conflicts
        }

    roster.status = "validated"

    _add_audit(
        db,
        roster_id,
        "roster_validated",
        "roster",
        roster_id,
        {
            "old_status": old_status,
            "new_status": "validated",
            "total_conflicts": len(conflicts)
        },
        current_user
    )

    db.commit()
    db.refresh(roster)

    return {
        "status": "success",
        "message": "Roster validated successfully.",
        "roster_id": roster_id,
        "roster_status": roster.status,
        "total_conflicts": len(conflicts),
        "conflicts": conflicts
    }


# ==================================================
# GET ROSTER CONFLICTS
# ==================================================

@router.get("/{roster_id}/conflicts")
def get_roster_conflicts(
    roster_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    get_roster_or_404(roster_id, db)

    conflicts = build_roster_conflicts(roster_id, db)

    critical = [
        item for item in conflicts
        if item.get("severity") == "Critical"
    ]

    warnings = [
        item for item in conflicts
        if item.get("severity") == "Warning"
    ]

    informational = [
        item for item in conflicts
        if item.get("severity") == "Informational"
    ]

    return {
        "status": "success",
        "roster_id": roster_id,
        "total_conflicts": len(conflicts),
        "critical": len(critical),
        "warnings": len(warnings),
        "informational": len(informational),
        "conflicts": conflicts
    }


# ==================================================
# UPDATE ROSTER STATUS
# ==================================================

@router.put("/{roster_id}/status")
def update_roster_status(
    roster_id: int,
    data: RosterStatusUpdateRequest,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    roster = get_roster_or_404(roster_id, db)

    allowed_statuses = [
        "draft",
        "generated",
        "validated",
        "pending_approval",
        "published"
    ]

    if data.status not in allowed_statuses:
        raise HTTPException(
            status_code=400,
            detail=f"Invalid status. Allowed values: {allowed_statuses}"
        )

    if data.status == "validated":
        raise HTTPException(
            status_code=400,
            detail="Use POST /rosters/{roster_id}/validate to validate roster."
        )

    if data.status == "pending_approval":
        if roster.status != "validated":
            raise HTTPException(
                status_code=400,
                detail="Only validated rosters can be sent for approval."
            )

    if data.status == "published":
        if roster.status != "pending_approval":
            raise HTTPException(
                status_code=400,
                detail="Only approved rosters can be published."
            )

        conflicts = build_roster_conflicts(roster_id, db)

        critical = [
            item for item in conflicts
            if item.get("severity") == "Critical"
        ]

        if critical:
            raise HTTPException(
                status_code=400,
                detail={
                    "message": "Roster cannot be published because critical conflicts exist.",
                    "total_critical_conflicts": len(critical),
                    "conflicts": critical
                }
            )

    old_status = roster.status
    roster.status = data.status

    _add_audit(
        db,
        roster_id,
        "roster_status_changed",
        "roster",
        roster_id,
        {
            "old_status": old_status,
            "new_status": data.status
        },
        current_user
    )

    db.commit()
    db.refresh(roster)

    return {
        "status": "success",
        "message": "Roster status updated successfully.",
        "roster_id": roster.id,
        "roster_status": roster.status
    }


# ==================================================
# MANUAL ROSTER ENTRY MANAGEMENT
# ==================================================

def validate_manual_entry_data(roster_id, data, db):
    roster = get_roster_or_404(roster_id, db)

    if (
        data.work_date.month != roster.month
        or data.work_date.year != roster.year
    ):
        raise HTTPException(
            status_code=400,
            detail="Assignment date must belong to the roster month and year."
        )

    employee = db.query(Employee).filter(
        Employee.id == data.employee_id
    ).first()

    if not employee:
        raise HTTPException(
            status_code=404,
            detail="Employee not found."
        )

    brand = db.query(Brand).filter(
        Brand.id == data.brand_id
    ).first()

    if not brand:
        raise HTTPException(
            status_code=404,
            detail="Brand not found."
        )

    process = db.query(OperationalProcess).filter(
        OperationalProcess.id == data.process_id
    ).first()

    if not process:
        raise HTTPException(
            status_code=404,
            detail="Process not found."
        )

    assignment = db.query(ResourceAssignment).filter(
        ResourceAssignment.employee_id == data.employee_id,
        ResourceAssignment.brand_id == data.brand_id,
        ResourceAssignment.process_id == data.process_id,
        ResourceAssignment.status == "active"
    ).first()

    if not assignment:
        raise HTTPException(
            status_code=400,
            detail="No active resource assignment exists for this employee, brand and process."
        )

    return roster


def reset_roster_after_manual_edit(roster):
    roster.status = "generated"


# ADD ENTRY
@router.post("/{roster_id}/entries")
def add_roster_entry(
    roster_id: int,
    data: ManualRosterEntryCreate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    roster = get_roster_or_404(roster_id, db)

    if roster.status == "published":
        raise HTTPException(
            status_code=400,
            detail="Published roster cannot be edited."
        )

    validate_manual_entry_data(roster_id, data, db)

    duplicate = db.query(RosterEntry).filter(
        RosterEntry.roster_period_id == roster_id,
        RosterEntry.work_date == data.work_date,
        RosterEntry.employee_id == data.employee_id,
        RosterEntry.process_id == data.process_id
    ).first()

    if duplicate:
        raise HTTPException(
            status_code=409,
            detail="This employee is already assigned to this process on this date."
        )

    try:
        entry = RosterEntry(
            roster_period_id=roster_id,
            work_date=data.work_date,
            employee_id=data.employee_id,
            brand_id=data.brand_id,
            process_id=data.process_id,
            status="assigned"
        )

        db.add(entry)
        reset_roster_after_manual_edit(roster)
        db.flush()

        _add_audit(
            db,
            roster_id,
            "assignment_added",
            "roster_entry",
            entry.id,
            {
                "work_date": data.work_date.isoformat(),
                "employee_id": data.employee_id,
                "brand_id": data.brand_id,
                "process_id": data.process_id
            },
            current_user
        )

        db.commit()
        db.refresh(entry)
        db.refresh(roster)

    except Exception:
        db.rollback()
        raise HTTPException(
            status_code=500,
            detail="Failed to add roster assignment."
        )

    conflicts = build_roster_conflicts(roster_id, db)

    return {
        "status": "success",
        "message": "Roster assignment added successfully.",
        "roster_id": roster_id,
        "entry_id": entry.id,
        "roster_status": roster.status,
        "total_conflicts": len(conflicts),
        "conflicts": conflicts
    }


# UPDATE ENTRY
@router.put("/{roster_id}/entries/{entry_id}")
def update_roster_entry(
    roster_id: int,
    entry_id: int,
    data: ManualRosterEntryUpdate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    roster = get_roster_or_404(roster_id, db)

    if roster.status == "published":
        raise HTTPException(
            status_code=400,
            detail="Published roster cannot be edited."
        )

    entry = db.query(RosterEntry).filter(
        RosterEntry.id == entry_id,
        RosterEntry.roster_period_id == roster_id
    ).first()

    if not entry:
        raise HTTPException(
            status_code=404,
            detail="Roster entry not found."
        )

    updated_data = ManualRosterEntryCreate(
        work_date=(
            data.work_date
            if data.work_date is not None
            else entry.work_date
        ),
        employee_id=(
            data.employee_id
            if data.employee_id is not None
            else entry.employee_id
        ),
        brand_id=(
            data.brand_id
            if data.brand_id is not None
            else entry.brand_id
        ),
        process_id=(
            data.process_id
            if data.process_id is not None
            else entry.process_id
        )
    )

    validate_manual_entry_data(roster_id, updated_data, db)

    duplicate = db.query(RosterEntry).filter(
        RosterEntry.roster_period_id == roster_id,
        RosterEntry.work_date == updated_data.work_date,
        RosterEntry.employee_id == updated_data.employee_id,
        RosterEntry.process_id == updated_data.process_id,
        RosterEntry.id != entry_id
    ).first()

    if duplicate:
        raise HTTPException(
            status_code=409,
            detail="This employee is already assigned to this process on this date."
        )

    old_values = {
        "work_date": entry.work_date.isoformat(),
        "employee_id": entry.employee_id,
        "brand_id": entry.brand_id,
        "process_id": entry.process_id
    }

    try:
        entry.work_date = updated_data.work_date
        entry.employee_id = updated_data.employee_id
        entry.brand_id = updated_data.brand_id
        entry.process_id = updated_data.process_id

        reset_roster_after_manual_edit(roster)

        _add_audit(
            db,
            roster_id,
            "assignment_updated",
            "roster_entry",
            entry.id,
            {
                "before": old_values,
                "after": {
                    "work_date": updated_data.work_date.isoformat(),
                    "employee_id": updated_data.employee_id,
                    "brand_id": updated_data.brand_id,
                    "process_id": updated_data.process_id
                }
            },
            current_user
        )

        db.commit()
        db.refresh(entry)
        db.refresh(roster)

    except Exception:
        db.rollback()
        raise HTTPException(
            status_code=500,
            detail="Failed to update roster assignment."
        )

    conflicts = build_roster_conflicts(roster_id, db)

    return {
        "status": "success",
        "message": "Roster assignment updated successfully.",
        "roster_id": roster_id,
        "entry_id": entry.id,
        "roster_status": roster.status,
        "total_conflicts": len(conflicts),
        "conflicts": conflicts
    }


# DELETE ENTRY
@router.delete("/{roster_id}/entries/{entry_id}")
def delete_roster_entry(
    roster_id: int,
    entry_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    roster = get_roster_or_404(roster_id, db)

    if roster.status == "published":
        raise HTTPException(
            status_code=400,
            detail="Published roster cannot be edited."
        )

    entry = db.query(RosterEntry).filter(
        RosterEntry.id == entry_id,
        RosterEntry.roster_period_id == roster_id
    ).first()

    if not entry:
        raise HTTPException(
            status_code=404,
            detail="Roster entry not found."
        )

    deleted_values = {
        "work_date": entry.work_date.isoformat(),
        "employee_id": entry.employee_id,
        "brand_id": entry.brand_id,
        "process_id": entry.process_id
    }

    try:
        db.delete(entry)
        reset_roster_after_manual_edit(roster)

        _add_audit(
            db,
            roster_id,
            "assignment_deleted",
            "roster_entry",
            entry_id,
            deleted_values,
            current_user
        )

        db.commit()
        db.refresh(roster)

    except Exception:
        db.rollback()
        raise HTTPException(
            status_code=500,
            detail="Failed to delete roster assignment."
        )

    conflicts = build_roster_conflicts(roster_id, db)

    return {
        "status": "success",
        "message": "Roster assignment deleted successfully.",
        "roster_id": roster_id,
        "roster_status": roster.status,
        "total_conflicts": len(conflicts),
        "conflicts": conflicts
    }


# ==================================================
# SMART CONFLICT RESOLUTION
# Backup employee recommendations + impact analysis
# ==================================================

def _employee_unavailability_reason(employee_id, work_day, db):
    """Return a human-readable reason when an employee cannot work on a date."""
    employee = db.query(Employee).filter(
        Employee.id == employee_id
    ).first()

    if not employee:
        return "Employee not found."

    if employee.employment_status != "active":
        return "Employee is inactive."

    if employee.availability_status != "available":
        return "Employee is not marked as available."

    weekly_rule = db.query(WeeklyOffRule).filter(
        WeeklyOffRule.employee_id == employee_id,
        WeeklyOffRule.is_active == True
    ).first()

    if employee_has_weekly_off(
        employee_id,
        work_day,
        {weekly_rule.employee_id: weekly_rule} if weekly_rule else {}
    ):
        return "Employee has a weekly off on this date."

    approved_leave = db.query(LeaveRequest).filter(
        LeaveRequest.employee_id == employee_id,
        LeaveRequest.status == "approved",
        LeaveRequest.is_active == True,
        LeaveRequest.start_date <= work_day,
        LeaveRequest.end_date >= work_day
    ).first()

    if approved_leave:
        return "Employee has approved leave on this date."

    approved_comp_off = db.query(CompOff).filter(
        CompOff.employee_id == employee_id,
        CompOff.status == "approved",
        CompOff.is_active == True,
        CompOff.comp_off_date == work_day
    ).first()

    if approved_comp_off:
        return "Employee has approved comp-off on this date."

    return None


def _candidate_workload(
    employee_id,
    work_day,
    roster_id,
    db,
    exclude_entry_id=None
):
    query = db.query(RosterEntry).filter(
        RosterEntry.employee_id == employee_id,
        RosterEntry.work_date == work_day
    )

    if exclude_entry_id is not None:
        query = query.filter(
            RosterEntry.id != exclude_entry_id
        )

    existing_count = query.count()

    employee = db.query(Employee).filter(
        Employee.id == employee_id
    ).first()

    max_workload = int(
        getattr(employee, "max_daily_workload", 1) or 1
    ) if employee else 1

    return existing_count, max_workload


def _get_backup_candidates(roster_id, entry, db):
    candidates = db.query(Employee).join(
        ResourceAssignment,
        ResourceAssignment.employee_id == Employee.id
    ).filter(
        ResourceAssignment.brand_id == entry.brand_id,
        ResourceAssignment.process_id == entry.process_id,
        ResourceAssignment.status == "active",
        Employee.employment_status == "active",
        Employee.availability_status == "available",
        Employee.id != entry.employee_id
    ).all()

    # Remove duplicate employees without SQL DISTINCT
    unique_candidates = {
        employee.id: employee
        for employee in candidates
    }
    candidates = list(unique_candidates.values())

    results = []

    for candidate in candidates:
        reason = _employee_unavailability_reason(
            candidate.id,
            entry.work_date,
            db
        )

        if reason:
            continue

        current_load, max_load = _candidate_workload(
            candidate.id,
            entry.work_date,
            roster_id,
            db,
            exclude_entry_id=entry.id
        )

        if current_load >= max_load:
            continue

        results.append({
            "employee_id": candidate.id,
            "employee_code": candidate.employee_id,
            "employee_name": candidate.full_name,
            "pod_id": candidate.pod_id,
            "current_daily_workload": current_load,
            "maximum_daily_workload": max_load,
            "remaining_capacity": max_load - current_load,
            "recommended": len(results) == 0
        })

    results.sort(
        key=lambda item: (
            -item["remaining_capacity"],
            item["current_daily_workload"],
            item["employee_name"].lower()
        )
    )

    for index, item in enumerate(results):
        item["recommended"] = index == 0

    return results


@router.get("/{roster_id}/entries/{entry_id}/backup-suggestions")
def get_backup_employee_suggestions(
    roster_id: int,
    entry_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    """Suggest eligible, available employees for one roster assignment."""

    get_roster_or_404(roster_id, db)

    entry = db.query(RosterEntry).filter(
        RosterEntry.id == entry_id,
        RosterEntry.roster_period_id == roster_id
    ).first()

    if not entry:
        raise HTTPException(
            status_code=404,
            detail="Roster entry not found."
        )

    candidates = _get_backup_candidates(
        roster_id,
        entry,
        db
    )

    return {
        "status": "success",
        "roster_id": roster_id,
        "entry_id": entry.id,
        "work_date": entry.work_date.isoformat(),
        "brand_id": entry.brand_id,
        "process_id": entry.process_id,
        "current_employee_id": entry.employee_id,
        "total_suggestions": len(candidates),
        "suggestions": candidates,
        "message": (
            "Eligible backup employees found."
            if candidates
            else "No eligible backup employee is available for this date."
        )
    }


@router.post("/{roster_id}/entries/{entry_id}/impact-analysis")
def analyze_roster_entry_impact(
    roster_id: int,
    entry_id: int,
    data: ImpactAnalysisRequest,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    """
    Preview a proposed employee replacement without saving it.
    The manager must still use the existing PUT entry endpoint to apply it.
    """

    roster = get_roster_or_404(roster_id, db)

    if roster.status == "published":
        raise HTTPException(
            status_code=400,
            detail="Published roster cannot be changed."
        )

    entry = db.query(RosterEntry).filter(
        RosterEntry.id == entry_id,
        RosterEntry.roster_period_id == roster_id
    ).first()

    if not entry:
        raise HTTPException(
            status_code=404,
            detail="Roster entry not found."
        )

    proposed = db.query(Employee).filter(
        Employee.id == data.proposed_employee_id
    ).first()

    if not proposed:
        raise HTTPException(
            status_code=404,
            detail="Proposed employee not found."
        )

    current_conflicts = build_roster_conflicts(
        roster_id,
        db
    )

    eligibility = db.query(ResourceAssignment).filter(
        ResourceAssignment.employee_id == proposed.id,
        ResourceAssignment.brand_id == entry.brand_id,
        ResourceAssignment.process_id == entry.process_id,
        ResourceAssignment.status == "active"
    ).first()

    blockers = []

    if proposed.employment_status != "active":
        blockers.append("Employee is inactive.")

    if proposed.availability_status != "available":
        blockers.append("Employee is not marked as available.")

    if not eligibility:
        blockers.append(
            "Employee is not assigned to this brand and process."
        )

    unavailable_reason = _employee_unavailability_reason(
        proposed.id,
        entry.work_date,
        db
    )

    if unavailable_reason:
        blockers.append(unavailable_reason)

    current_load, max_load = _candidate_workload(
        proposed.id,
        entry.work_date,
        roster_id,
        db,
        exclude_entry_id=entry.id
    )

    if current_load >= max_load:
        blockers.append(
            "Employee has no remaining daily workload capacity."
        )

    process_entries = db.query(RosterEntry).filter(
        RosterEntry.roster_period_id == roster_id,
        RosterEntry.process_id == entry.process_id,
        RosterEntry.work_date == entry.work_date
    ).count()

    process = db.query(OperationalProcess).filter(
        OperationalProcess.id == entry.process_id
    ).first()

    required_staff = (
        int(process.minimum_required_staffing or 0)
        if process else 0
    )

    projected_conflicts = list(current_conflicts)

    if not blockers:
        projected_conflicts = [
            conflict for conflict in current_conflicts
            if not (
                conflict.get("date") == entry.work_date.isoformat()
                and conflict.get("employee_id") == entry.employee_id
                and conflict.get("process_id") == entry.process_id
            )
        ]

    return {
        "status": "success",
        "roster_id": roster_id,
        "entry_id": entry.id,
        "preview_only": True,
        "change": {
            "date": entry.work_date.isoformat(),
            "brand_id": entry.brand_id,
            "process_id": entry.process_id,
            "from_employee": {
                "id": entry.employee_id,
                "name": (
                    db.query(Employee.full_name)
                    .filter(Employee.id == entry.employee_id)
                    .scalar()
                )
            },
            "to_employee": {
                "id": proposed.id,
                "name": proposed.full_name
            }
        },
        "eligible": len(blockers) == 0,
        "blockers": blockers,
        "impact": {
            "process_staff_before": process_entries,
            "process_staff_after": process_entries,
            "minimum_required_staff": required_staff,
            "process_coverage_preserved": (
                process_entries >= required_staff
            ),
            "proposed_employee_daily_workload_before": current_load,
            "proposed_employee_daily_workload_after": current_load + 1,
            "proposed_employee_daily_workload_limit": max_load,
            "current_total_conflicts": len(current_conflicts),
            "projected_total_conflicts": len(projected_conflicts)
        },
        "message": (
            "Replacement appears eligible. Review the impact, then apply it using the roster edit action."
            if not blockers
            else "Replacement is not eligible. Review the blockers before making changes."
        )
    }