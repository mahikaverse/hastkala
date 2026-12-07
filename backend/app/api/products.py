import base64
import json
import logging
import os
import time
import uuid
from pathlib import Path
from typing import Any, Dict, List, Optional

import httpx
from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field

from app.core.config import settings
from app.core.supabase import get_supabase

logger = logging.getLogger("hastkala.api.products")

DEFAULT_STORE_UUID = "550e8400-e29b-41d4-a716-446655440002"
DEFAULT_ARTISAN_UUID = "550e8400-e29b-41d4-a716-446655440001"

router = APIRouter(prefix="/api/products", tags=["Products"])

DATA_DIR = Path(__file__).resolve().parent.parent.parent / "data"
PRODUCTS_FILE = DATA_DIR / "products.json"
UPLOADS_DIR = DATA_DIR / "uploads"

# Ensure data directories exist
DATA_DIR.mkdir(parents=True, exist_ok=True)
UPLOADS_DIR.mkdir(parents=True, exist_ok=True)


class ProductCreatePayload(BaseModel):
    id: Optional[str] = None
    name: str
    price: float
    original_price: Optional[float] = None
    product_type: Optional[str] = "Handmade"
    category: Optional[str] = "Handcrafted"
    craft: Optional[str] = ""
    material: Optional[str] = ""
    brand: Optional[str] = ""
    supplier_details: Optional[str] = ""
    color: Optional[str] = ""
    size: Optional[str] = ""
    weight: Optional[str] = ""
    artisan_name: Optional[str] = "Artisan"
    artisan_id: Optional[str] = "ap_1"
    store_id: Optional[str] = "st_1"
    location: Optional[str] = "India"
    description: Optional[str] = ""
    craft_story: Optional[str] = ""
    artisan_intro: Optional[str] = ""
    cultural_significance: Optional[str] = ""
    making_time: Optional[str] = ""
    making_process: Optional[str] = ""
    production_capacity: Optional[str] = ""
    min_order_quantity: Optional[int] = None
    restocking_time: Optional[str] = ""
    customization_available: Optional[bool] = None
    bulk_order_available: Optional[bool] = None
    reorder_available: Optional[bool] = None
    specifications: Optional[Dict[str, Any]] = None
    tags: Optional[List[str]] = Field(default_factory=list)
    image_base64: Optional[str] = None
    image_url: Optional[str] = None
    image_urls: Optional[List[str]] = Field(default_factory=list)
    stock: Optional[int] = 10
    is_published: Optional[bool] = True


def _load_products() -> List[Dict[str, Any]]:
    if not PRODUCTS_FILE.exists():
        return []
    try:
        with open(PRODUCTS_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
            return data if isinstance(data, list) else []
    except Exception as e:
        logger.error(f"Failed to read products file: {e}")
        return []


def _save_products(products: List[Dict[str, Any]]) -> None:
    try:
        with open(PRODUCTS_FILE, "w", encoding="utf-8") as f:
            json.dump(products, f, indent=2, ensure_ascii=False)
    except Exception as e:
        logger.error(f"Failed to save products file: {e}")


def _supabase_enabled() -> bool:
    return bool(settings.SUPABASE_URL and settings.SUPABASE_SECRET_KEY)


def _to_uuid(val: Optional[str], fallback: Optional[str] = None) -> str:
    if val:
        try:
            return str(uuid.UUID(str(val)))
        except Exception:
            if fallback:
                return fallback
            return str(uuid.uuid5(uuid.NAMESPACE_DNS, f"hastkala:{val}"))
    return fallback or str(uuid.uuid4())


def _normalize_supabase_product(row: Dict[str, Any]) -> Dict[str, Any]:
    imgs = [u for u in (row.get("image_urls") or []) if u]
    return {
        "id": row.get("id"),
        "store_id": row.get("store_id"),
        "artisan_id": row.get("artisan_id"),
        "name": row.get("name") or "",
        "description": row.get("description") or "",
        "price": float(row.get("price") or 0),
        "original_price": float(row["discount_price"]) if row.get("discount_price") is not None else float(row.get("price") or 0),
        "category": row.get("category") or "Handcrafted",
        "craft": row.get("craft_type") or "",
        "material": row.get("material") or "",
        "weight": row.get("weight") or "",
        "size": row.get("dimensions") or "",
        "image_url": imgs[0] if imgs else "",
        "image_urls": imgs,
        "stock": int(row.get("stock_quantity") or 0),
        "is_published": bool(row.get("is_published", True)),
        "tags": list(row.get("tags") or []),
        "created_at": row.get("created_at") or "",
    }


def _upsert_product_to_supabase(product_dict: Dict[str, Any]) -> None:
    if not _supabase_enabled():
        return
    try:
        sb = get_supabase()
        sb_id = _to_uuid(product_dict.get("id"))
        imgs = [u for u in (product_dict.get("image_urls") or []) if u]
        if not imgs and product_dict.get("image_url"):
            imgs = [product_dict["image_url"]]
        row = {
            "id": sb_id,
            "store_id": _to_uuid(product_dict.get("store_id"), DEFAULT_STORE_UUID),
            "artisan_id": _to_uuid(product_dict.get("artisan_id"), DEFAULT_ARTISAN_UUID),
            "name": product_dict.get("name") or "Product",
            "description": product_dict.get("description") or "",
            "price": float(product_dict.get("price") or 0),
            "discount_price": float(product_dict["original_price"]) if product_dict.get("original_price") else None,
            "category": product_dict.get("category") or "Handcrafted",
            "craft_type": product_dict.get("craft") or "",
            "material": product_dict.get("material") or "",
            "weight": product_dict.get("weight") or "",
            "dimensions": product_dict.get("size") or "",
            "image_urls": imgs,
            "stock_quantity": int(product_dict.get("stock") or 10),
            "is_published": bool(product_dict.get("is_published", True)),
            "tags": list(product_dict.get("tags") or []),
            "status": "approved",
            "visibility": "public",
        }
        sb.table("products").upsert(row).execute()
    except Exception as e:
        logger.warning(f"Failed to upsert product to Supabase: {e}")


def _upload_to_supabase_storage(filename: str, file_bytes: bytes, content_type: str = "image/jpeg") -> Optional[str]:
    url = settings.SUPABASE_URL
    key = settings.SUPABASE_SECRET_KEY
    if not url or not key:
        return None

    try:
        storage_url = f"{url}/storage/v1/object/products/{filename}"
        headers = {
            "Authorization": f"Bearer {key}",
            "apikey": key,
            "Content-Type": content_type,
            "x-upsert": "true",
        }
        with httpx.Client(timeout=6.0) as client:
            resp = client.post(storage_url, headers=headers, content=file_bytes)
            if resp.status_code in (200, 201):
                public_url = f"{url}/storage/v1/object/public/products/{filename}"
                logger.info(f"Uploaded product image to Supabase Storage: {public_url}")
                return public_url
            else:
                logger.warning(f"Supabase storage upload returned status {resp.status_code}: {resp.text}")
    except Exception as e:
        logger.warning(f"Failed to upload to Supabase Storage: {e}")
    return None


@router.post("", status_code=status.HTTP_201_CREATED)
def create_product(payload: ProductCreatePayload):
    product_id = payload.id or f"prod_{int(time.time())}_{uuid.uuid4().hex[:6]}"
    final_image_url = payload.image_url or ""

    # Process image if provided as base64
    if payload.image_base64 and len(payload.image_base64) > 50:
        try:
            b64_str = payload.image_base64
            if "," in b64_str:
                b64_str = b64_str.split(",", 1)[1]
            image_bytes = base64.b64decode(b64_str)

            # 1. Save local backup file
            image_filename = f"{product_id}.jpg"
            local_path = UPLOADS_DIR / image_filename
            with open(local_path, "wb") as img_file:
                img_file.write(image_bytes)

            # 2. Upload to Supabase Storage for permanent cloud URL
            supabase_url = _upload_to_supabase_storage(image_filename, image_bytes)
            if supabase_url:
                final_image_url = supabase_url
            else:
                # Fallback to server-hosted static URL (absolute once PUBLIC_BASE_URL is set)
                relative = f"/uploads/{image_filename}"
                final_image_url = f"{settings.base_url}{relative}" if settings.base_url else relative
        except Exception as e:
            logger.error(f"Failed to process product image: {e}")

    deduped_urls = []
    seen_urls = set()
    if final_image_url:
        deduped_urls.append(final_image_url)
        seen_urls.add(final_image_url.strip())
    for idx_u, u in enumerate(list(payload.image_urls or [])):
        s = (u or "").strip()
        if not s:
            continue
        # If image_base64 produced a new primary URL, skip a local/data URI at index 0
        # so the uploaded primary image is not duplicated alongside its local path.
        if idx_u == 0 and payload.image_base64 and (
            s.startswith("data:")
            or s.startswith("file://")
            or s.startswith("/data/")
            or s.startswith("/storage/")
            or s.startswith("/var/")
            or (len(s) > 2 and s[1] == ":" and s[2] in ("\\", "/"))
        ):
            continue
        if s not in seen_urls:
            seen_urls.add(s)
            deduped_urls.append(s)

    product_dict = {
        "id": product_id,
        "name": payload.name,
        "price": payload.price,
        "original_price": payload.original_price or payload.price,
        "product_type": payload.product_type or "Handmade",
        "category": payload.category or "Handcrafted",
        "craft": payload.craft or "",
        "material": payload.material or "",
        "brand": payload.brand or "",
        "supplier_details": payload.supplier_details or "",
        "color": payload.color or "",
        "size": payload.size or "",
        "weight": payload.weight or "",
        "artisan_name": payload.artisan_name or "Artisan",
        "artisan_id": payload.artisan_id or "ap_1",
        "store_id": payload.store_id or "st_1",
        "location": payload.location or "India",
        "description": payload.description or "",
        "craft_story": payload.craft_story or "",
        "artisan_intro": payload.artisan_intro or "",
        "cultural_significance": payload.cultural_significance or "",
        "making_time": payload.making_time or "",
        "making_process": payload.making_process or "",
        "production_capacity": payload.production_capacity or "",
        "min_order_quantity": payload.min_order_quantity,
        "restocking_time": payload.restocking_time or "",
        "customization_available": payload.customization_available,
        "bulk_order_available": payload.bulk_order_available,
        "reorder_available": payload.reorder_available,
        "specifications": payload.specifications or {},
        "tags": payload.tags or [],
        "image_url": final_image_url,
        "image_urls": deduped_urls,
        "stock": payload.stock or 10,
        "is_published": payload.is_published,
        "created_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }

    products = _load_products()
    # Replace if existing with same id, else prepend
    idx = next((i for i, p in enumerate(products) if p.get("id") == product_id), -1)
    if idx >= 0:
        products[idx] = product_dict
    else:
        products.insert(0, product_dict)

    _save_products(products)
    _upsert_product_to_supabase(product_dict)
    logger.info(f"Product '{payload.name}' (id: {product_id}) saved successfully! Image: {final_image_url}")

    return {
        "success": True,
        "message": "Product published and saved successfully!",
        "product": product_dict,
    }


@router.get("")
def list_products(store_id: Optional[str] = None):
    if _supabase_enabled():
        try:
            sb = get_supabase()
            q = sb.table("products").select("*").order("created_at", desc=True)
            if store_id:
                q = q.eq("store_id", _to_uuid(store_id, DEFAULT_STORE_UUID))
            rows = q.execute().data or []
            products = [_normalize_supabase_product(r) for r in rows]
            return {
                "success": True,
                "count": len(products),
                "products": products,
            }
        except Exception as e:
            logger.warning(f"Supabase list_products failed, falling back to local JSON: {e}")

    products = _load_products()
    if store_id:
        products = [p for p in products if p.get("store_id") == store_id]
    return {
        "success": True,
        "count": len(products),
        "products": products,
    }


@router.get("/{product_id}")
def get_product(product_id: str):
    if _supabase_enabled():
        try:
            sb = get_supabase()
            sb_id = _to_uuid(product_id)
            rows = sb.table("products").select("*").eq("id", sb_id).limit(1).execute().data or []
            if rows:
                return {"success": True, "product": _normalize_supabase_product(rows[0])}
        except Exception as e:
            logger.warning(f"Supabase get_product failed, falling back to local JSON: {e}")

    products = _load_products()
    for p in products:
        if p.get("id") == product_id:
            return {"success": True, "product": p}
    raise HTTPException(status_code=404, detail="Product not found")
