from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.audit_log import AuditLog
from app.models.roster_period import RosterPeriod
from app.core.auth import require_roles

router = APIRouter(
    prefix="/rosters",
    tags=["Roster Audit History"]
)


@router.get("/{roster_id}/audit-history")
def get_roster_audit_history(
    roster_id: int,
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_roles("admin", "manager"))
):
    roster = (
        db.query(RosterPeriod)
        .filter(RosterPeriod.id == roster_id)
        .first()
    )

    if not roster:
        raise HTTPException(
            status_code=404,
            detail="Roster not found."
        )

    query = db.query(AuditLog).filter(
        AuditLog.roster_id == roster_id
    )

    total = query.count()

    logs = (
        query
        .order_by(AuditLog.created_at.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )

    return {
        "status": "success",
        "roster_id": roster_id,
        "total": total,
        "audit_history": [
            {
                "id": item.id,
                "action": item.action,
                "entity_type": item.entity_type,
                "entity_id": item.entity_id,
                "actor": {
                    "user_id": item.actor_user_id,
                    "email": item.actor_email,
                    "role": item.actor_role
                },
                "details": item.details,
                "created_at": (
                    item.created_at.isoformat()
                    if item.created_at else None
                )
            }
            for item in logs
        ]
    }