
import json
import os

from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, EmailStr
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.user_role import UserRole
from app.core.auth import get_current_user, require_roles
from fastapi.security import OAuth2PasswordRequestForm

router = APIRouter(prefix="/auth", tags=["Authentication"])

SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_ANON_KEY = os.getenv("SUPABASE_ANON_KEY")


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class RoleUpdateRequest(BaseModel):
    role: str


@router.post("/login")
def login(data: OAuth2PasswordRequestForm = Depends()):
    if not SUPABASE_URL or not SUPABASE_ANON_KEY:
        raise HTTPException(
            status_code=500,
            detail="Supabase environment variables are missing."
        )

    payload = json.dumps({
        "email": data.username,
        "password": data.password
    }).encode("utf-8")

    request = Request(
        f"{SUPABASE_URL.rstrip('/')}/auth/v1/token?grant_type=password",
        data=payload,
        headers={
            "apikey": SUPABASE_ANON_KEY,
            "Content-Type": "application/json"
        },
        method="POST"
    )

    try:
        with urlopen(request, timeout=15) as response:
            result = json.loads(response.read().decode("utf-8"))

        return {
            "status": "success",
            "message": "Login successful.",
            "access_token": result["access_token"],
            "refresh_token": result.get("refresh_token"),
            "token_type": "bearer",
            "expires_in": result.get("expires_in"),
            "user": {
                "id": result["user"]["id"],
                "email": result["user"]["email"]
            }
        }

    except HTTPError:
        raise HTTPException(
            status_code=401,
            detail="Invalid email or password."
        )

    except (URLError, TimeoutError):
        raise HTTPException(
            status_code=503,
            detail="Supabase authentication service unavailable."
        )


@router.get("/me")
def get_me(
    current_user: dict = Depends(get_current_user)
):
    return {
        "status": "success",
        "user": current_user
    }


@router.get("/users")
def get_all_users(
    db: Session = Depends(get_db),
    admin: dict = Depends(require_roles("admin"))
):
    users = db.query(UserRole).order_by(UserRole.created_at.desc()).all()

    return {
        "status": "success",
        "total": len(users),
        "users": [
            {
                "user_id": user.user_id,
                "email": user.email,
                "role": user.role,
                "created_at": user.created_at
            }
            for user in users
        ]
    }



@router.put("/users/{user_id}/role")
def update_user_role(
    user_id: str,
    data: RoleUpdateRequest,
    db: Session = Depends(get_db),
    admin: dict = Depends(require_roles("admin"))
):
    if data.role not in ["admin", "manager", "employee"]:
        raise HTTPException(
            status_code=400,
            detail="Invalid role."
        )

    user = db.query(UserRole).filter(
        UserRole.user_id == user_id
    ).first()

    if not user:
        raise HTTPException(
            status_code=404,
            detail="User role record not found."
        )

    user.role = data.role
    db.commit()
    db.refresh(user)

    return {
        "status": "success",
        "message": "User role updated successfully.",
        "user_id": user.user_id,
        "email": user.email,
        "role": user.role
    }
