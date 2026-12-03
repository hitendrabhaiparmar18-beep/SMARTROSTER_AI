# SMARTROSTER AI
### Intelligent Workforce Scheduling & Roster Management System

**Developed for:** Datastraw Technologies – AI Tech Internship Assessment  
**Project Type:** AI-Powered Workforce Management System  
**Frontend:** Flutter Web  
**Backend:** Python, FastAPI  
**Database:** Supabase PostgreSQL  
**Scheduling Engine:** Google OR-Tools

---

## 1. Project Overview

SMARTROSTER AI is a browser-based workforce scheduling and roster management system designed to simplify employee allocation across multiple brands, pods, and operational processes.

The system helps organizations generate monthly employee rosters while considering operating calendars, employee availability, weekly offs, public holidays, planned leaves, compensatory offs, and minimum staffing requirements.

It also provides roster validation, conflict detection, manual editing, backup employee suggestions, and audit history.

## 2. Key Features

- Monthly roster generation.
- Employee, brand, pod, and process management.
- Employee allocation across brands and processes.
- Brand-specific and process-specific operating calendars.
- Weekly-off management.
- Public holiday management.
- Leave request management.
- Compensatory-off management.
- Minimum staffing requirements.
- Roster conflict detection and validation.
- Manual roster editing.
- Employee replacement and backup suggestions.
- Impact analysis for proposed changes.
- Roster approval and publishing workflow.
- Audit history of roster changes.
- Company, Pod, Brand, Process, and Employee views.
- CSV and Excel roster export.

## 3. Technology Stack

| Component | Technology |
|---|---|
| Frontend | Flutter Web |
| Backend | Python FastAPI |
| Database | Supabase PostgreSQL |
| ORM | SQLAlchemy |
| Scheduling Optimization | Google OR-Tools |
| API Documentation | Swagger UI |
| Data Exchange | REST API, JSON |
| Export | CSV, Excel |

## 4. System Architecture

The application follows a frontend-backend-database architecture.

```text
             USER
               |
               v
        FLUTTER WEB UI
               |
          REST API
               |
               v
         FASTAPI BACKEND
               |
       BUSINESS LOGIC
               |
       SCHEDULING ENGINE
         (OR-TOOLS)
               |
               v
       SQLALCHEMY ORM
               |
               v
       SUPABASE POSTGRESQL
```

The Flutter frontend communicates with the FastAPI backend through REST APIs. The backend processes scheduling requirements, validates assignments, and stores roster information in PostgreSQL.

## 5. Database Design

The system uses the following main database models:

| Model | Purpose |
|---|---|
| Employee | Stores employee details, availability, and allocation information |
| Brand | Stores brand information, assigned resources, and staffing requirements |
| Pod | Organizes employees and brands into operational groups |
| OperationalProcess | Stores processes associated with brands |
| ResourceAssignment | Connects employees, brands, processes, and optional pods |
| RosterPeriod | Stores monthly roster periods |
| RosterEntry | Stores daily employee assignments |
| OperatingCalendar | Defines brand or process working calendars |
| PublicHoliday | Stores public holiday information |
| LeaveRequest | Stores employee leave requests |
| WeeklyOffRule | Stores weekly-off and preferred-day rules |
| CompOff | Stores compensatory-off records |
| AuditLog | Stores roster activity and change history |

### Important relationships

- An employee can have multiple resource assignments.
- A resource assignment connects an employee, brand, process, and optionally a pod.
- Each operational process belongs to a brand through `brand_id`.
- A roster period contains multiple roster entries.
- Each roster entry identifies an employee, brand, process, and working date.
- An operating calendar can belong to either a brand or a process.
- Public holidays can be associated with an operating calendar.

Employee and brand allocation information is also maintained through JSON fields in the relevant models.

## 6. Roster Generation and Scheduling Logic

The roster generation process considers the following scheduling conditions:

1. Employee availability.
2. Employee weekly-off rules.
3. Approved leave requests.
4. Public holidays.
5. Compensatory-off records.
6. Brand and process operating calendars.
7. Minimum staffing requirements.
8. Employee resource assignments.

Google OR-Tools is used as the scheduling optimization technology.

The scheduling objective is to create a roster that satisfies operational requirements while avoiding invalid employee assignments.

### Single-resource and multi-resource brands

The system supports different staffing requirements through employee assignments and minimum staffing configuration.

- Single-resource brands require one assigned employee for the relevant process.
- Multi-resource brands can require multiple employees.
- Minimum staffing requirements define the number of employees required for a process.

## 7. Conflict Detection and Resolution

The system validates generated and modified roster entries against scheduling requirements.

Examples of possible scheduling conflicts include:

- Employee assigned during approved leave.
- Employee assigned on a weekly-off day.
- Employee assigned on a non-working calendar date.
- Minimum staffing requirement not satisfied.
- Duplicate employee assignment for the same roster, date, and process.

When a roster needs modification, the system supports manual changes, employee replacement, backup suggestions, and revalidation.

If staffing requirements cannot be satisfied, the roster should be reviewed and the unresolved staffing requirement addressed rather than treating an invalid assignment as valid.

## 8. Five Roster Views

SMARTROSTER AI provides five different perspectives:

1. **Company View:** Overall roster information across the organization.
2. **Pod View:** Employee assignments organized by pod.
3. **Brand View:** Brand-specific roster information.
4. **Process View:** Assignments organized by operational process.
5. **Employee View:** Individual employee work schedules.

These views help managers understand staffing from different organizational levels.

## 9. Manual Control and Audit History

The system supports human involvement in roster management.

Managers can review generated schedules, make manual changes, replace assigned employees, validate the modified roster, and publish the roster.

Audit history records actions associated with roster changes, including the action type, affected entity, actor information, details, and timestamp.

This provides traceability for important roster operations.

## 10. Project Setup Instructions

### Prerequisites

Install the following tools:

- Python
- Flutter SDK
- Git
- Google Chrome
- Supabase PostgreSQL database

### Step 1: Clone the repository

```bash
git clone https://github.com/hitendrabhaiparmar18-beep/SMARTROSTER_AI.git
cd SMARTROSTER_AI
```

### Step 2: Configure the backend

```bash
cd backend
```

Create a virtual environment:

```bash
python -m venv venv
```

Activate it in Windows PowerShell:

```powershell
.\venv\Scripts\Activate.ps1
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Create a `.env` file inside the backend folder and configure the database connection:

```env
DATABASE_URL=your_supabase_postgresql_connection_string
```

Use your own Supabase database credentials. Do not commit the `.env` file to GitHub.

### Step 3: Start the backend

From the backend directory:

```bash
uvicorn app.main:app --reload
```

Backend URL:

```text
http://127.0.0.1:8000
```

Swagger API documentation:

```text
http://127.0.0.1:8000/docs
```

### Step 4: Configure the Flutter frontend

Open another terminal:

```bash
cd frontend
```

Install Flutter dependencies:

```bash
flutter pub get
```

### Step 5: Run the frontend

```bash
flutter run -d chrome
```

The application will open in Google Chrome.

**Note:** The current frontend API configuration uses the local backend URL. Before deployment, update the API base URLs to point to the deployed backend.

## 11. Assessment Reasoning Questions

### Q1. How did you model employees, brands, processes, and pods?

The database contains separate models for employees, brands, pods, and operational processes.

ResourceAssignment connects employees with brands and processes and can optionally associate a pod.

RosterEntry stores the actual daily employee allocation, while RosterPeriod represents the monthly scheduling period.

This design separates employee information, resource allocation, and actual roster assignments.

### Q2. How does roster generation work?

The scheduling process considers employee availability, weekly offs, leave requests, compensatory offs, public holidays, operating calendars, and minimum staffing requirements.

Google OR-Tools is used as the scheduling optimization technology. Generated assignments are then validated against scheduling rules.

### Q3. How do you handle single-resource and multi-resource brands?

Staffing requirements are configured through resource assignments and minimum staffing requirements.

A process requiring one employee can be configured with minimum staffing of one, while processes requiring additional employees can use higher staffing requirements.

### Q4. What happens when a single resource becomes unavailable?

The system supports backup employee suggestions and employee replacement.

A manager can review a suggested replacement, update the roster, and validate the resulting assignments.

If no suitable replacement is available, the staffing requirement needs manual review.

### Q5. What happens when requirements conflict or staffing is insufficient?

The roster validation process identifies scheduling conflicts.

Examples include leave conflicts, weekly-off conflicts, non-working calendar dates, and insufficient staffing.

Managers can review the conflicts, make corrections, and validate the roster again.

### Q6. Which decisions are automated and which remain human-controlled?

Roster generation and validation are handled by the backend scheduling logic.

Managers retain control over reviewing assignments, making manual changes, selecting replacements, and publishing the final roster.

This approach combines automated scheduling with human supervision.

### Q7. How would the system scale if employee and brand counts doubled?

The system uses separate database models and resource assignments to organize employees, brands, pods, and processes.

For larger workloads, the system could be improved through database indexing, optimized scheduling constraints, background job processing, API pagination, and caching.

These improvements would help handle larger scheduling workloads.

### Q8. What would you improve with one additional week?

With one additional week, I would focus on:

- Improving scheduling optimization and workload fairness.
- Strengthening automated conflict resolution.
- Improving employee preference handling.
- Adding automated roster regeneration after changes.
- Improving deployment reliability and monitoring.
- Expanding automated testing.
- Improving reporting and notification functionality.

## 12. Repository

**GitHub Repository:**

https://github.com/hitendrabhaiparmar18-beep/SMARTROSTER_AI

## 13. Deployment

The application is designed for browser-based access.

The frontend and backend can be deployed separately, with Supabase PostgreSQL used as the database.

Before deployment:

- Configure the production database connection.
- Update frontend API URLs.
- Configure backend environment variables.
- Enable appropriate CORS origins.
- Verify API connectivity and database access.
- Test roster generation and validation in the deployed environment.

## 14. Project Objective

The objective of SMARTROSTER AI is to simplify workforce planning, reduce manual scheduling effort, improve resource utilization, and provide managers with a structured and transparent roster management system.

---

**Project:** SMARTROSTER AI  
**Assessment:** Datastraw Technologies – AI Tech Internship  
**Repository:** https://github.com/hitendrabhaiparmar18-beep/SMARTROSTER_AI