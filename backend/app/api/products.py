import base64
import logging
import time
import uuid
from typing import List, Optional

from fastapi import APIRouter, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session
from fastapi import Depends

from app.core.config import settings
from app.core.database import get_db
from app.core.storage import save_upload
from app.models import Product, Store

logger = logging.getLogger("rackai.api.products")

router = APIRouter(prefix="/api/products", tags=["Products"])


class ProductCreatePayload(BaseModel):
    id: Optional[str] = None
    name: str
    price: float
    original_price: Optional[float] = None
    category: Optional[str] = "Handcrafted"
    craft: Optional[str] = ""
    material: Optional[str] = ""
    color: Optional[str] = ""
    artisan_name: Optional[str] = "Artisan"
    artisan_id: Optional[str] = "ap_1"
    store_id: Optional[str] = "st_1"
    location: Optional[str] = "India"
    description: Optional[str] = ""
    craft_story: Optional[str] = ""
    making_time: Optional[str] = ""
    tags: Optional[List[str]] = Field(default_factory=list)
    image_base64: Optional[str] = None
    image_url: Optional[str] = None
    stock: Optional[int] = 10
    is_published: Optional[bool] = True


def _product_to_dict(p: Product) -> dict:
    image_urls = p.image_urls or []
    return {
        "id": p.id,
        "name": p.name,
        "price": float(p.price or 0),
        "original_price": float(p.original_price or p.price or 0),
        "category": p.category or "Handcrafted",
        "craft": p.craft_type or "",
        "material": p.material or "",
        "color": p.color or "",
        "artisan_name": p.artisan_name or "Artisan",
        "artisan_id": p.artisan_id or "",
        "store_id": p.store_id or "",
        "location": p.location or "India",
        "description": p.description or "",
        "craft_story": p.craft_story or "",
        "making_time": p.making_time or "",
        "tags": p.tags or [],
        "image_url": image_urls[0] if image_urls else "",
        "stock": p.stock_quantity or 0,
        "is_published": p.is_published,
        "status": p.status,
        "visibility": p.visibility,
        "created_at": p.created_at.strftime("%Y-%m-%dT%H:%M:%SZ") if p.created_at else None,
    }


def _resolve_artisan_store(db: Session, artisan_id: str, store_id: str):
    from app.models import Artisan

    artisan = db.get(Artisan, artisan_id) if artisan_id else None
    store = db.get(Store, store_id) if store_id else None
    if store is None and artisan is not None and artisan.stores:
        store = artisan.stores[0]
    return artisan, store


@router.post("", status_code=status.HTTP_201_CREATED)
def create_product(payload: ProductCreatePayload, db: Session = Depends(get_db)):
    product_id = payload.id or f"prod_{int(time.time())}_{uuid.uuid4().hex[:6]}"
    final_image_url = payload.image_url or ""

    if payload.image_base64 and len(payload.image_base64) > 50:
        try:
            b64_str = payload.image_base64
            if "," in b64_str:
                b64_str = b64_str.split(",", 1)[1]
            image_bytes = base64.b64decode(b64_str)
            image_filename = f"{product_id}.jpg"
            # Saves under backend/uploads/products/ with UUID name; returns /uploads/products/...
            final_image_url = save_upload(
                image_bytes, image_filename, subfolder="products", content_type="image/jpeg"
            )
        except ValueError as ve:
            logger.warning(f"Product image rejected: {ve}")
        except Exception as e:
            logger.error(f"Failed to process product image: {e}")

    artisan, store = _resolve_artisan_store(db, payload.artisan_id or "", payload.store_id or "")

    product = db.get(Product, product_id)
    if product is None:
        product = Product(id=product_id)
        db.add(product)

    product.name = payload.name
    product.price = payload.price
    product.original_price = payload.original_price or payload.price
    product.category = payload.category or "Handcrafted"
    product.craft_type = payload.craft or ""
    product.material = payload.material or ""
    product.color = payload.color or ""
    product.artisan_name = payload.artisan_name or "Artisan"
    product.artisan_id = artisan.id if artisan else None
    product.store_id = store.id if store else None
    product.location = payload.location or "India"
    product.description = payload.description or ""
    product.craft_story = payload.craft_story or ""
    product.making_time = payload.making_time or ""
    product.tags = payload.tags or []
    product.image_urls = [final_image_url] if final_image_url else []
    product.stock_quantity = payload.stock or 10
    product.is_published = payload.is_published if payload.is_published is not None else True
    product.status = "approved"
    product.visibility = "public"

    db.commit()
    db.refresh(product)
    product_dict = _product_to_dict(product)
    logger.info(f"Product '{payload.name}' (id: {product_id}) saved successfully!")

    return {
        "success": True,
        "message": "Product published and saved successfully!",
        "product": product_dict,
    }


@router.get("")
def list_products(
    store_id: Optional[str] = None,
    status_filter: Optional[str] = Query(None, alias="status"),
    visibility: Optional[str] = None,
    category: Optional[str] = None,
    craft_type: Optional[str] = None,
    material: Optional[str] = None,
    min_price: Optional[float] = None,
    max_price: Optional[float] = None,
    search: Optional[str] = None,
    limit: int = 50,
    db: Session = Depends(get_db),
):
    q = select(Product)
    if store_id:
        q = q.where(Product.store_id == store_id)
    if status_filter:
        q = q.where(Product.status == status_filter)
    if visibility:
        q = q.where(Product.visibility == visibility)
    if category:
        q = q.where(Product.category == category)
    if craft_type:
        q = q.where(Product.craft_type.ilike(f"%{craft_type}%"))
    if material:
        q = q.where(Product.material.ilike(f"%{material}%"))
    if min_price is not None:
        q = q.where(Product.price >= min_price)
    if max_price is not None:
        q = q.where(Product.price <= max_price)
    if search:
        like = f"%{search}%"
        q = q.where(
            Product.name.ilike(like)
            | Product.description.ilike(like)
            | Product.craft_type.ilike(like)
        )
    q = q.order_by(Product.created_at.desc()).limit(limit)
    products = db.scalars(q).all()
    return {
        "success": True,
        "count": len(products),
        "products": [_product_to_dict(p) for p in products],
    }


@router.get("/categories")
def list_categories(db: Session = Depends(get_db)):
    rows = db.scalars(
        select(Product.category)
        .where(Product.status == "approved", Product.visibility == "public")
        .distinct()
    ).all()
    cats = sorted({c for c in rows if c})
    return {"success": True, "categories": cats}


@router.get("/craft-types")
def list_craft_types(db: Session = Depends(get_db)):
    rows = db.scalars(
        select(Product.craft_type)
        .where(Product.status == "approved", Product.visibility == "public")
        .distinct()
    ).all()
    types = sorted({c for c in rows if c})
    return {"success": True, "craft_types": types}


@router.get("/{product_id}")
def get_product(product_id: str, db: Session = Depends(get_db)):
    product = db.get(Product, product_id)
    if product is None:
        raise HTTPException(status_code=404, detail="Product not found")
    return {"success": True, "product": _product_to_dict(product)}
