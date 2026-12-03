
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app.database import get_db
from app.models.brand import Brand
from app.schemas.brand import (
    BrandCreate,
    BrandUpdate,
    BrandResponse
)

router = APIRouter(
    prefix="/brands",
    tags=["Brand Management"]
)

# CREATE BRAND
@router.post("/", response_model=BrandResponse, status_code=201)
def create_brand(brand_data: BrandCreate, db: Session = Depends(get_db)):

    existing = db.query(Brand).filter(
        (Brand.brand_id == brand_data.brand_id) |
        (Brand.brand_name == brand_data.brand_name)
    ).first()

    if existing:
        raise HTTPException(
            status_code=409,
            detail="Brand ID or Brand Name already exists"
        )

    new_brand = Brand(**brand_data.model_dump())

    try:
        db.add(new_brand)
        db.commit()
        db.refresh(new_brand)
        return new_brand
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Duplicate brand data")

# GET ALL BRANDS
@router.get("/", response_model=list[BrandResponse])
def get_brands(db: Session = Depends(get_db)):
    return db.query(Brand).order_by(Brand.id).all()

# GET BRAND BY ID
@router.get("/{brand_id}", response_model=BrandResponse)
def get_brand(brand_id: int, db: Session = Depends(get_db)):

    brand = db.query(Brand).filter(Brand.id == brand_id).first()

    if not brand:
        raise HTTPException(status_code=404, detail="Brand not found")

    return brand

# UPDATE BRAND
@router.put("/{brand_id}", response_model=BrandResponse)
def update_brand(
    brand_id: int,
    brand_data: BrandUpdate,
    db: Session = Depends(get_db)
):

    brand = db.query(Brand).filter(Brand.id == brand_id).first()

    if not brand:
        raise HTTPException(status_code=404, detail="Brand not found")

    update_data = brand_data.model_dump(exclude_unset=True)

    if "brand_name" in update_data:
        existing = db.query(Brand).filter(
            Brand.brand_name == update_data["brand_name"],
            Brand.id != brand_id
        ).first()

        if existing:
            raise HTTPException(
                status_code=409,
                detail="Brand name already exists"
            )

    for key, value in update_data.items():
        setattr(brand, key, value)

    try:
        db.commit()
        db.refresh(brand)
        return brand
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Duplicate brand data")

# DEACTIVATE BRAND
@router.delete("/{brand_id}")
def deactivate_brand(brand_id: int, db: Session = Depends(get_db)):

    brand = db.query(Brand).filter(Brand.id == brand_id).first()

    if not brand:
        raise HTTPException(status_code=404, detail="Brand not found")

    brand.client_status = "inactive"
    db.commit()

    return {
        "message": "Brand deactivated successfully",
        "brand_id": brand.brand_id
    }