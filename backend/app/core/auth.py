
import json
import os
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.user_role import UserRole

SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_ANON_KEY = os.getenv("SUPABASE_ANON_KEY")

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")


def verify_supabase_token(token: str):
    if not SUPABASE_URL or not SUPABASE_ANON_KEY:
        raise HTTPException(
            status_code=500,
            detail="Supabase environment variables are missing."
        )

    request = Request(
        f"{SUPABASE_URL.rstrip('/')}/auth/v1/user",
        headers={
            "apikey": SUPABASE_ANON_KEY,
            "Authorization": f"Bearer {token}",
        },
        method="GET"
    )

    try:
        with urlopen(request, timeout=15) as response:
            user = json.loads(response.read().decode("utf-8"))

        if not user.get("id") or not user.get("email"):
            raise HTTPException(
                status_code=401,
                detail="Invalid authentication token."
            )

        return user

    except HTTPError:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired access token."
        )
    except (URLError, TimeoutError):
        raise HTTPException(
            status_code=503,
            detail="Supabase authentication service unavailable."
        )


def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: Session = Depends(get_db)
):
    auth_user = verify_supabase_token(token)

    user_role = db.query(UserRole).filter(
        UserRole.user_id == auth_user["id"]
    ).first()

    if not user_role:
        raise HTTPException(
            status_code=403,
            detail="User role not configured. Contact administrator."
        )

    return {
        "id": auth_user["id"],
        "email": auth_user["email"],
        "role": user_role.role
    }


def require_roles(*allowed_roles):
    def role_checker(
        current_user: dict = Depends(get_current_user)
    ):
        if current_user["role"] not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You do not have permission to access this resource."
            )

        return current_user

    return role_checker
