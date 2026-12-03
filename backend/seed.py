"""
SMARTROSTER AI - Sample Dataset Seeder

Run from backend folder:
    python seed.py

"""

from datetime import date
from sqlalchemy.exc import IntegrityError

from app.database import SessionLocal
from app.models.employee import Employee
from app.models.brand import Brand
from app.models.process import OperationalProcess
from app.models.pod import Pod
from app.models.assignment import ResourceAssignment
from app.models.operating_calendar import OperatingCalendar
from app.models.weekly_off import WeeklyOffRule
from app.models.public_holiday import PublicHoliday
from app.models.leave_request import LeaveRequest
from app.models.comp_off import CompOff


BRANDS = [
    ("BR-001", "Northstar Retail"),
    ("BR-002", "BluePeak Finance"),
    ("BR-003", "UrbanCart"),
    ("BR-004", "Nova Healthcare"),
    ("BR-005", "BrightLearn"),
    ("BR-006", "GreenLeaf Foods"),
    ("BR-007", "Apex Telecom"),
    ("BR-008", "CloudNine Travel"),
    ("BR-009", "MetroWorks"),
    ("BR-010", "Silverline Media"),
]

PODS = [
    ("POD-01", "Alpha Pod"),
    ("POD-02", "Bravo Pod"),
    ("POD-03", "Charlie Pod"),
    ("POD-04", "Delta Pod"),
    ("POD-05", "Echo Pod"),
]

PROCESS_NAMES = [
    ("PROC-01", "Customer Support", "Customer queries and issue resolution"),
    ("PROC-02", "Order Operations", "Order processing and fulfilment support"),
    ("PROC-03", "Quality Assurance", "Quality checks and process audits"),
    ("PROC-04", "Data Operations", "Data validation and reporting"),
    ("PROC-05", "Back Office", "Administrative and back-office operations"),
]

WEEKDAYS = [
    "Monday", "Tuesday", "Wednesday", "Thursday",
    "Friday", "Saturday", "Sunday"
]


def get_or_create_brand(db, code, name):
    item = db.query(Brand).filter(Brand.brand_id == code).first()

    if item:
        return item

    item = Brand(
        brand_id=code,
        brand_name=name,
        description=f"Demo client brand: {name}",
        client_status="active",
        assigned_employees=[],
        assigned_processes=[],
        operating_calendar={},
        minimum_staffing_requirements={"default": 1},
    )

    db.add(item)
    db.flush()
    return item


def get_or_create_pod(db, code, name):
    item = db.query(Pod).filter(Pod.pod_id == code).first()

    if item:
        return item

    item = Pod(
        pod_id=code,
        pod_name=name,
        description=f"Sample delivery team: {name}",
        assigned_employees=[],
        assigned_brands=[],
        status="active",
    )

    db.add(item)
    db.flush()
    return item


def get_or_create_process(db, code, name, description, brand_id):
    item = db.query(OperationalProcess).filter(
        OperationalProcess.process_id == code
    ).first()

    if item:
        return item

    item = OperationalProcess(
        process_id=code,
        process_name=name,
        description=description,
        brand_id=brand_id,
        operating_rules={"shift": "general", "sample": True},
        minimum_required_staffing=1,
        status="active",
    )

    db.add(item)
    db.flush()
    return item


def main():
    db = SessionLocal()

    created = {
        "brands": 0,
        "pods": 0,
        "processes": 0,
        "employees": 0,
        "resource_assignments": 0,
        "calendars": 0,
        "weekly_off_rules": 0,
        "public_holidays": 0,
        "leave_requests": 0,
        "comp_offs": 0,
    }

    try:
        # 1. Create 10 brands
        brands = []

        for code, name in BRANDS:
            before = db.query(Brand).filter(
                Brand.brand_id == code
            ).first()

            brand = get_or_create_brand(db, code, name)

            if before is None:
                created["brands"] += 1

            brands.append(brand)

        # 2. Create 5 pods
        pods = []

        for code, name in PODS:
            before = db.query(Pod).filter(
                Pod.pod_id == code
            ).first()

            pod = get_or_create_pod(db, code, name)

            if before is None:
                created["pods"] += 1

            pods.append(pod)

        db.flush()

        # 3. Create 5 operational processes
        processes = []

        for index, (code, name, description) in enumerate(PROCESS_NAMES):
            before = db.query(OperationalProcess).filter(
                OperationalProcess.process_id == code
            ).first()

            process = get_or_create_process(
                db,
                code,
                name,
                description,
                brands[index].id
            )

            if before is None:
                created["processes"] += 1

            processes.append(process)

        # 4. Create 30 employees
        employees = []

        for number in range(1, 31):
            employee_code = f"EMP-{number:03d}"

            existing = db.query(Employee).filter(
                Employee.employee_id == employee_code
            ).first()

            if existing:
                employee = existing

            else:
                process_index = (number - 1) % len(processes)
                brand_index = process_index
                pod_index = (number - 1) % len(pods)

                employee = Employee(
                    employee_id=employee_code,
                    full_name=f"Sample Employee {number:02d}",
                    email=f"employee{number:02d}@smartroster.demo",
                    contact_number=f"+91990000{number:04d}",

                    designation=[
                        "Support Associate",
                        "Operations Executive",
                        "Quality Analyst",
                        "Data Associate",
                        "Back Office Executive"
                    ][process_index],

                    pod_id=pods[pod_index].id,
                    employment_status="active",

                    joining_date=date(
                        2024 + ((number - 1) % 3),
                        1 + ((number - 1) % 12),
                        1
                    ),

                    weekly_off_config={
                        "days": [
                            ["Sunday"],
                            ["Saturday"],
                            ["Monday"]
                        ][(number - 1) % 3]
                    },

                    availability_status="available",
                    max_daily_workload=1 if number % 4 else 2,

                    assigned_brands=[brands[brand_index].id],
                    assigned_processes=[processes[process_index].id],
                )

                db.add(employee)
                db.flush()

                created["employees"] += 1

            employees.append(employee)

        # 5. Create employee-brand-process assignments
        for number, employee in enumerate(employees, start=1):
            process_index = (number - 1) % len(processes)

            process = processes[process_index]
            brand = brands[process_index]

            assignment = db.query(ResourceAssignment).filter(
                ResourceAssignment.employee_id == employee.id,
                ResourceAssignment.brand_id == brand.id,
                ResourceAssignment.process_id == process.id,
            ).first()

            if not assignment:
                db.add(ResourceAssignment(
                    employee_id=employee.id,
                    brand_id=brand.id,
                    process_id=process.id,
                    pod_id=employee.pod_id,
                    status="active",
                ))

                created["resource_assignments"] += 1

        # 6. Create 5 different operating calendars
        calendar_configs = [
            ("Calendar - 365 Day", "type_a", WEEKDAYS, True, []),

            ("Calendar - Holidays Off", "type_b", WEEKDAYS, False, []),

            ("Calendar - Sunday Off", "type_c", WEEKDAYS[:6], False, []),

            (
                "Calendar - Weekdays",
                "custom",
                WEEKDAYS[:5],
                False,
                [{"date": "2027-01-02", "is_working": True}]
            ),

            (
                "Calendar - Flexible",
                "custom",
                WEEKDAYS,
                False,
                [{"date": "2027-01-03", "is_working": False}]
            ),
        ]

        for index, process in enumerate(processes):
            existing = db.query(OperatingCalendar).filter(
                OperatingCalendar.process_id == process.id
            ).first()

            if not existing:
                (
                    name,
                    cal_type,
                    days,
                    holidays_working,
                    exceptions
                ) = calendar_configs[index]

                db.add(OperatingCalendar(
                    process_id=process.id,
                    brand_id=None,
                    calendar_name=name,
                    calendar_type=cal_type,
                    working_weekdays=days,
                    public_holidays_working=holidays_working,
                    date_exceptions=exceptions,
                    minimum_staffing={"default": 1},
                    is_active=True,
                ))

                created["calendars"] += 1

        db.flush()

        # 7. Create weekly-off rules
        off_patterns = [
            ["Sunday"],
            ["Saturday"],
            ["Monday"],
            ["Friday"],
            ["Tuesday"]
        ]

        for number, employee in enumerate(employees, start=1):
            existing = db.query(WeeklyOffRule).filter(
                WeeklyOffRule.employee_id == employee.id
            ).first()

            if not existing:
                days = off_patterns[
                    (number - 1) % len(off_patterns)
                ]

                db.add(WeeklyOffRule(
                    employee_id=employee.id,
                    weekly_off_days=days,
                    frequency_per_month=4,
                    preferred_days=days,
                    effective_from=date(2027, 1, 1),
                    effective_to=None,
                    is_active=True,
                ))

                created["weekly_off_rules"] += 1

        # 8. Create public holidays
        holidays = [
            ("New Year's Day", date(2027, 1, 1)),
            ("Republic Day", date(2027, 1, 26)),
        ]

        for name, holiday_date in holidays:
            existing = db.query(PublicHoliday).filter(
                PublicHoliday.holiday_name == name,
                PublicHoliday.holiday_date == holiday_date,
            ).first()

            if not existing:
                db.add(PublicHoliday(
                    holiday_name=name,
                    holiday_date=holiday_date,
                    location="India",
                    calendar_id=None,
                    holiday_type="public",
                    description="Sample public holiday for roster testing",
                    is_active=True,
                ))

                created["public_holidays"] += 1

        # 9. Create approved leave
        leave_employee = employees[0]

        existing_leave = db.query(LeaveRequest).filter(
            LeaveRequest.employee_id == leave_employee.id,
            LeaveRequest.start_date == date(2027, 1, 11),
            LeaveRequest.end_date == date(2027, 1, 12),
        ).first()

        if not existing_leave:
            db.add(LeaveRequest(
                employee_id=leave_employee.id,
                leave_type="casual",
                start_date=date(2027, 1, 11),
                end_date=date(2027, 1, 12),
                status="approved",
                reason="Sample approved leave for testing",
                is_active=True,
            ))

            created["leave_requests"] += 1

        # 10. Create approved comp-off
        comp_employee = employees[1]

        existing_comp = db.query(CompOff).filter(
            CompOff.employee_id == comp_employee.id,
            CompOff.comp_off_date == date(2027, 1, 20),
        ).first()

        if not existing_comp:
            db.add(CompOff(
                employee_id=comp_employee.id,
                earned_date=date(2027, 1, 10),
                comp_off_date=date(2027, 1, 20),
                status="approved",
                reason="Sample comp-off for testing",
                is_active=True,
            ))

            created["comp_offs"] += 1

        db.commit()

        print("\nSMARTROSTER AI sample data seeding completed!")

        print("\nNew records created:")

        for key, value in created.items():
            print(f"{key}: {value}")

        print("\nCurrent database totals:")

        print(
            f"Employees: {db.query(Employee).count()} "
            "(required: >= 30)"
        )

        print(
            f"Brands: {db.query(Brand).count()} "
            "(required: >= 10)"
        )

        print(
            f"Pods: {db.query(Pod).count()} "
            "(required: >= 5)"
        )

        print(
            f"Processes: {db.query(OperationalProcess).count()} "
            "(required: 4-5)"
        )

        print(
            f"Resource assignments: "
            f"{db.query(ResourceAssignment).count()}"
        )

        print(
            f"Operating calendars: "
            f"{db.query(OperatingCalendar).count()}"
        )

        print(
            f"Weekly-off rules: "
            f"{db.query(WeeklyOffRule).count()}"
        )

        print(
            f"Public holidays: "
            f"{db.query(PublicHoliday).count()}"
        )

        print(
            f"Leave requests: "
            f"{db.query(LeaveRequest).count()}"
        )

        print(
            f"Comp-offs: "
            f"{db.query(CompOff).count()}"
        )

    except IntegrityError as exc:
        db.rollback()
        print("Database integrity error. Transaction rolled back.")
        print(str(exc))
        raise

    except Exception:
        db.rollback()
        raise

    finally:
        db.close()


if __name__ == "__main__":
    main()