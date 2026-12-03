
import csv
from io import StringIO, BytesIO

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session
from sqlalchemy import func

from openpyxl import Workbook

from app.database import get_db

from app.models.employee import Employee
from app.models.leave_request import LeaveRequest
from app.models.roster_period import RosterPeriod
from app.models.roster_entry import RosterEntry


router = APIRouter(
    prefix="/reports",
    tags=["Reports"]
)


# ==================================================
# COMMON EXPORT HELPERS
# ==================================================

def export_csv(filename, headers, rows):

    output = StringIO()
    writer = csv.writer(output)

    writer.writerow(headers)
    writer.writerows(rows)

    output.seek(0)

    return StreamingResponse(
        iter([output.getvalue()]),
        media_type="text/csv",
        headers={
            "Content-Disposition": f"attachment; filename={filename}"
        }
    )


def export_excel(filename, sheet_name, headers, rows):

    workbook = Workbook()
    worksheet = workbook.active
    worksheet.title = sheet_name

    worksheet.append(headers)

    for row in rows:
        worksheet.append(row)

    # Format header
    for cell in worksheet[1]:
        cell.font = cell.font.copy(bold=True)

    worksheet.freeze_panes = "A2"
    worksheet.auto_filter.ref = worksheet.dimensions

    # Auto column width
    for column in worksheet.columns:
        max_length = 0
        column_letter = column[0].column_letter

        for cell in column:
            if cell.value is not None:
                max_length = max(
                    max_length,
                    len(str(cell.value))
                )

        worksheet.column_dimensions[column_letter].width = min(
            max_length + 3,
            35
        )

    output = BytesIO()
    workbook.save(output)
    output.seek(0)

    return StreamingResponse(
        output,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={
            "Content-Disposition": f"attachment; filename={filename}"
        }
    )


# ==================================================
# MONTHLY ROSTER REPORT
# ==================================================

def get_roster_report_data(roster_id, db):

    roster = db.query(RosterPeriod).filter(
        RosterPeriod.id == roster_id
    ).first()

    if not roster:
        raise HTTPException(
            status_code=404,
            detail="Roster not found"
        )

    entries = db.query(RosterEntry).filter(
        RosterEntry.roster_period_id == roster_id
    ).order_by(
        RosterEntry.work_date
    ).all()

    headers = [
        "Entry ID",
        "Work Date",
        "Employee ID",
        "Brand ID",
        "Process ID",
        "Assignment Status"
    ]

    rows = [
        [
            entry.id,
            entry.work_date.isoformat(),
            entry.employee_id,
            entry.brand_id,
            entry.process_id,
            entry.status
        ]
        for entry in entries
    ]

    return roster, headers, rows


@router.get("/rosters/{roster_id}")
def get_roster_report(
    roster_id: int,
    db: Session = Depends(get_db)
):

    roster, headers, rows = get_roster_report_data(
        roster_id,
        db
    )

    return {
        "status": "success",
        "roster_id": roster.id,
        "month": roster.month,
        "year": roster.year,
        "roster_status": roster.status,
        "total_assignments": len(rows),
        "columns": headers,
        "data": rows
    }


@router.get("/rosters/{roster_id}/csv")
def export_roster_csv(
    roster_id: int,
    db: Session = Depends(get_db)
):

    roster, headers, rows = get_roster_report_data(
        roster_id,
        db
    )

    filename = (
        f"roster_{roster.month}_{roster.year}.csv"
    )

    return export_csv(filename, headers, rows)


@router.get("/rosters/{roster_id}/excel")
def export_roster_excel(
    roster_id: int,
    db: Session = Depends(get_db)
):

    roster, headers, rows = get_roster_report_data(
        roster_id,
        db
    )

    filename = (
        f"roster_{roster.month}_{roster.year}.xlsx"
    )

    return export_excel(
        filename,
        "Roster Report",
        headers,
        rows
    )


# ==================================================
# EMPLOYEE WORKLOAD REPORT
# ==================================================

def get_employee_workload_data(db):

    employees = db.query(Employee).order_by(
        Employee.id
    ).all()

    assignment_counts = dict(
        db.query(
            RosterEntry.employee_id,
            func.count(RosterEntry.id)
        ).group_by(
            RosterEntry.employee_id
        ).all()
    )

    headers = [
        "Employee ID",
        "Employment Status",
        "Availability Status",
        "Total Assignments"
    ]

    rows = []

    for employee in employees:

        rows.append([
            employee.id,
            employee.employment_status,
            employee.availability_status,
            assignment_counts.get(employee.id, 0)
        ])

    return headers, rows


@router.get("/employees/workload")
def get_employee_workload_report(
    db: Session = Depends(get_db)
):

    headers, rows = get_employee_workload_data(db)

    return {
        "status": "success",
        "total_employees": len(rows),
        "columns": headers,
        "data": rows
    }


@router.get("/employees/workload/csv")
def export_employee_workload_csv(
    db: Session = Depends(get_db)
):

    headers, rows = get_employee_workload_data(db)

    return export_csv(
        "employee_workload_report.csv",
        headers,
        rows
    )


@router.get("/employees/workload/excel")
def export_employee_workload_excel(
    db: Session = Depends(get_db)
):

    headers, rows = get_employee_workload_data(db)

    return export_excel(
        "employee_workload_report.xlsx",
        "Employee Workload",
        headers,
        rows
    )


# ==================================================
# LEAVE REPORT
# ==================================================

def get_leave_report_data(db):

    leaves = db.query(LeaveRequest).order_by(
        LeaveRequest.id.desc()
    ).all()

    headers = [
        "Leave ID",
        "Employee ID",
        "Start Date",
        "End Date",
        "Status",
        "Is Active"
    ]

    rows = []

    for leave in leaves:

        rows.append([
            leave.id,
            leave.employee_id,
            leave.start_date.isoformat(),
            leave.end_date.isoformat(),
            leave.status,
            leave.is_active
        ])

    return headers, rows


@router.get("/leaves")
def get_leave_report(
    db: Session = Depends(get_db)
):

    headers, rows = get_leave_report_data(db)

    return {
        "status": "success",
        "total_leave_requests": len(rows),
        "columns": headers,
        "data": rows
    }


@router.get("/leaves/csv")
def export_leave_csv(
    db: Session = Depends(get_db)
):

    headers, rows = get_leave_report_data(db)

    return export_csv(
        "leave_report.csv",
        headers,
        rows
    )


@router.get("/leaves/excel")
def export_leave_excel(
    db: Session = Depends(get_db)
):

    headers, rows = get_leave_report_data(db)

    return export_excel(
        "leave_report.xlsx",
        "Leave Report",
        headers,
        rows
    )
