import os
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.routers import employees
from app.routers import brands
from app.routers import processes
from app.routers import pods
from app.routers import assignments
from app.routers import operating_calendars
from app.routers import weekly_offs
from app.routers import public_holidays
from app.routers import leave_requests
from app.routers import dashboard
from app.routers import comp_offs
from app.routers import rosters
from app.routers import reports
from app.routers import auth
from app.routers import audit_history



app = FastAPI(
    title="SmartRoster AI API",
    description="AI Powered Employee Roster Management System",
    version="1.0.0"
)


# CORS Configuration for Flutter Web
allowed_origins = [
    origin.strip()
    for origin in os.getenv(
        "CORS_ORIGINS",
        "http://localhost:3000,http://localhost:5000"
    ).split(",")
    if origin.strip()
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=allowed_origins,
    allow_origin_regex=r"https?://(localhost|127\.0\.0\.1)(:\d+)?",
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
def home():
    return {
        "message": "Welcome to SmartRoster AI API"
    }


@app.get("/health")
def health_check():
    return {
        "status": "healthy"
    }


# Register API Routers
app.include_router(employees.router)
app.include_router(brands.router)
app.include_router(processes.router)
app.include_router(pods.router)
app.include_router(assignments.router)
app.include_router(operating_calendars.router)
app.include_router(weekly_offs.router)
app.include_router(public_holidays.router)
app.include_router(leave_requests.router)
app.include_router(dashboard.router)
app.include_router(comp_offs.router)
app.include_router(rosters.router)
app.include_router(reports.router)
app.include_router(auth.router)
app.include_router(audit_history.router)
