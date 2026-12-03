
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.database import get_db
from app.models.pod import Pod
from app.schemas.pod import PodCreate, PodUpdate, PodResponse

router = APIRouter(
    prefix="/pods",
    tags=["Pod Management"]
)


@router.post("/", response_model=PodResponse, status_code=201)
def create_pod(data: PodCreate, db: Session = Depends(get_db)):

    existing = db.query(Pod).filter(
        (Pod.pod_id == data.pod_id) |
        (Pod.pod_name == data.pod_name)
    ).first()

    if existing:
        raise HTTPException(
            status_code=400,
            detail="Pod ID or Pod Name already exists"
        )

    pod = Pod(**data.model_dump())

    db.add(pod)

    try:
        db.commit()
        db.refresh(pod)
        return pod
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=400,
            detail="Could not create pod"
        )


@router.get("/", response_model=list[PodResponse])
def get_pods(
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db)
):
    return db.query(Pod).offset(skip).limit(limit).all()


@router.get("/{pod_id}", response_model=PodResponse)
def get_pod(pod_id: int, db: Session = Depends(get_db)):

    pod = db.query(Pod).filter(Pod.id == pod_id).first()

    if not pod:
        raise HTTPException(status_code=404, detail="Pod not found")

    return pod


@router.put("/{pod_id}", response_model=PodResponse)
def update_pod(
    pod_id: int,
    data: PodUpdate,
    db: Session = Depends(get_db)
):

    pod = db.query(Pod).filter(Pod.id == pod_id).first()

    if not pod:
        raise HTTPException(status_code=404, detail="Pod not found")

    update_data = data.model_dump(exclude_unset=True)

    if "pod_name" in update_data:
        duplicate = db.query(Pod).filter(
            Pod.pod_name == update_data["pod_name"],
            Pod.id != pod_id
        ).first()

        if duplicate:
            raise HTTPException(
                status_code=400,
                detail="Pod name already exists"
            )

    for key, value in update_data.items():
        setattr(pod, key, value)

    db.commit()
    db.refresh(pod)

    return pod


@router.delete("/{pod_id}")
def deactivate_pod(pod_id: int, db: Session = Depends(get_db)):

    pod = db.query(Pod).filter(Pod.id == pod_id).first()

    if not pod:
        raise HTTPException(status_code=404, detail="Pod not found")

    pod.status = "inactive"

    db.commit()

    return {
        "message": "Pod deactivated successfully",
        "pod_id": pod.pod_id
    }
