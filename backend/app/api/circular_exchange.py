import base64
import json
import logging
import os
import re
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

import httpx
from fastapi import APIRouter, Depends, Header, HTTPException, Query, status
from pydantic import BaseModel, Field

from app.core.config import settings
from app.core.supabase import get_supabase
from app.services.circular_demo_seed import (
    DEMO_BUYER_ID,
    get_demo_account_name,
    is_demo_artisan_id,
)
from app.schemas.circular_exchange import (
    CircularMaterialCreateRequest,
    CircularMaterialCreateResponse,
    CircularMaterialDeleteResponse,
    CircularMaterialListResponse,
    CircularMaterialResponse,
    CircularMaterialUpdateRequest,
    CircularMaterialUpdateResponse,
    MaterialPoolDetailResponse,
    MaterialPoolListResponse,
    MaterialPoolSummary,
    PoolContributorItem,
)

logger = logging.getLogger("hastkala.api.circular_exchange")

router = APIRouter(prefix="/api/circular-exchange", tags=["Circular Exchange"])

TABLE_NAME = "circular_exchange_materials"
DATA_DIR = Path(__file__).resolve().parent.parent.parent / "data"
LOCAL_STORE_FILE = DATA_DIR / "circular_exchange_materials.json"
UPLOADS_DIR = DATA_DIR / "uploads"

DATA_DIR.mkdir(parents=True, exist_ok=True)
UPLOADS_DIR.mkdir(parents=True, exist_ok=True)


def _demo_data_enabled() -> bool:
    default_val = "true" if settings.DEBUG else "false"
    return os.getenv("CIRCULAR_DEMO_ENABLED", default_val).strip().lower() in (
        "1",
        "true",
        "yes",
    )


def _supabase_enabled() -> bool:
    return bool(settings.SUPABASE_URL and settings.SUPABASE_SECRET_KEY)


_TOKEN_CACHE: Dict[str, tuple[str, float]] = {}
_MISSING_TABLES: Dict[str, float] = {}
_ARTISAN_NAME_CACHE: Dict[str, tuple[str, float]] = {}


def _is_table_known_missing(table_name: str) -> bool:
    exp = _MISSING_TABLES.get(table_name)
    if exp and exp > time.monotonic():
        return True
    return False


def _mark_table_missing(table_name: str) -> None:
    _MISSING_TABLES[table_name] = time.monotonic() + 60.0


def _verify_supabase_token(token: str) -> str:
    """Verify a Supabase Auth JWT and return the authenticated user's ID."""
    if settings.DEBUG and token == "demo-buyer-local":
        return DEMO_BUYER_ID

    now = time.monotonic()
    cached = _TOKEN_CACHE.get(token)
    if cached and cached[1] > now:
        return cached[0]

    if not _supabase_enabled():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Authentication service is not configured.",
        )

    try:
        sb = get_supabase()
        user_resp = sb.auth.get_user(token)
        user = getattr(user_resp, "user", None)
        if user is not None and getattr(user, "id", None):
            uid = str(user.id)
            _TOKEN_CACHE[token] = (uid, now + 60.0)
            return uid
    except Exception as e:
        logger.debug(f"supabase.auth.get_user failed, trying REST fallback: {e}")

    # Fallback: verify directly against Supabase Auth /auth/v1/user
    try:
        url = f"{settings.SUPABASE_URL.rstrip('/')}/auth/v1/user"
        headers = {
            "Authorization": f"Bearer {token}",
            "apikey": settings.SUPABASE_SECRET_KEY,
        }
        with httpx.Client(timeout=6.0) as client:
            resp = client.get(url, headers=headers)
        if resp.status_code == 200:
            data = resp.json()
            uid = data.get("id")
            if uid:
                uid_str = str(uid)
                _TOKEN_CACHE[token] = (uid_str, now + 60.0)
                return uid_str
    except Exception as e:
        logger.warning(f"Supabase token verification error: {e}")

    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid or expired authentication token.",
    )


def get_current_artisan_id(authorization: Optional[str] = Header(default=None)) -> str:
    """Extract and verify the authenticated artisan ID from the Bearer token."""
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication required.",
        )
    token = authorization.split(" ", 1)[1].strip()
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication required.",
        )
    return _verify_supabase_token(token)


def _upload_image_to_supabase_storage(
    filename: str,
    file_bytes: bytes,
    content_type: str = "image/jpeg",
) -> Optional[str]:
    if not _supabase_enabled():
        return None
    url = settings.SUPABASE_URL
    key = settings.SUPABASE_SECRET_KEY

    object_path = f"circular-exchange/{filename}"
    try:
        storage_url = f"{url.rstrip('/')}/storage/v1/object/products/{object_path}"
        headers = {
            "Authorization": f"Bearer {key}",
            "apikey": key,
            "Content-Type": content_type,
            "x-upsert": "true",
        }
        with httpx.Client(timeout=3.0) as client:
            resp = client.post(storage_url, headers=headers, content=file_bytes)
            if resp.status_code in (200, 201):
                return f"{url.rstrip('/')}/storage/v1/object/public/products/{object_path}"
            logger.warning(
                f"Supabase storage upload returned status {resp.status_code}: {resp.text}"
            )
    except Exception as e:
        logger.warning(f"Failed to upload circular exchange image to Supabase Storage: {e}")
    return None


def _process_optional_images(
    material_id: str,
    image_base64: Optional[str],
    images_base64: Optional[List[str]],
    image_url: Optional[str],
) -> List[str]:
    candidates: List[str] = []
    if images_base64:
        candidates.extend([s for s in images_base64 if s and s.strip()])
    if image_base64 and image_base64.strip():
        candidates.insert(0, image_base64)

    decoded_items: List[tuple[int, str, bytes]] = []
    for idx, raw_b64 in enumerate(candidates[:5]):
        b64_str = raw_b64.strip()
        if "," in b64_str:
            b64_str = b64_str.split(",", 1)[1]
        try:
            image_bytes = base64.b64decode(b64_str, validate=True)
        except Exception:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Invalid image data provided.",
            )

        suffix = "" if idx == 0 else f"_{idx}"
        filename = f"ce_{material_id}{suffix}.jpg"
        local_path = UPLOADS_DIR / filename
        with open(local_path, "wb") as f:
            f.write(image_bytes)
        decoded_items.append((idx, filename, image_bytes))

    def _upload_one(item: tuple[int, str, bytes]) -> tuple[int, str]:
        idx, filename, image_bytes = item
        cloud_url = _upload_image_to_supabase_storage(filename, image_bytes)
        if cloud_url:
            return idx, cloud_url
        relative = f"/uploads/{filename}"
        return idx, (f"{settings.base_url}{relative}" if settings.base_url else relative)

    if len(decoded_items) == 1:
        urls = [_upload_one(decoded_items[0])[1]]
    elif decoded_items:
        with ThreadPoolExecutor(max_workers=min(5, len(decoded_items))) as pool:
            uploaded = list(pool.map(_upload_one, decoded_items))
        uploaded.sort(key=lambda x: x[0])
        urls = [u for _, u in uploaded]
    else:
        urls = []

    if not urls and image_url and image_url.strip():
        urls.append(image_url.strip())

    return urls


def _load_local_materials() -> List[Dict[str, Any]]:
    if not LOCAL_STORE_FILE.exists():
        return []
    try:
        with open(LOCAL_STORE_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
            return data if isinstance(data, list) else []
    except Exception as e:
        logger.error(f"Failed to read local circular exchange store: {e}")
        return []


def _save_local_materials(items: List[Dict[str, Any]]) -> None:
    try:
        with open(LOCAL_STORE_FILE, "w", encoding="utf-8") as f:
            json.dump(items, f, indent=2, ensure_ascii=False)
    except Exception as e:
        logger.error(f"Failed to save local circular exchange store: {e}")


def _normalize_colour_payload(
    colour_type: Optional[str],
    colours: Optional[List[str]],
    dominant_colour: Optional[str],
    background_colour: Optional[str],
) -> tuple[Optional[str], List[str], Optional[str], Optional[str]]:
    if colour_type == "Pure White":
        return "Pure White", ["Pure White"], "Pure White", None
    cleaned_colours = [str(c).strip() for c in (colours or []) if str(c).strip()]
    dom = dominant_colour.strip() if dominant_colour else None
    bg = background_colour.strip() if background_colour else None
    if dom and dom not in cleaned_colours:
        cleaned_colours.insert(0, dom)
    if bg and bg not in cleaned_colours:
        cleaned_colours.insert(0, bg)
    if colour_type == "Single Colour" and not dom and cleaned_colours:
        dom = cleaned_colours[0]
    return colour_type, cleaned_colours, dom, bg


def _normalize_row(row: Dict[str, Any]) -> Dict[str, Any]:
    desc = row.get("description")
    qty = float(row["quantity"])
    raw_urls = [str(u) for u in (row.get("image_urls") or []) if u]
    primary_url = row.get("image_url") or (raw_urls[0] if raw_urls else None)
    if primary_url and primary_url not in raw_urls:
        raw_urls.insert(0, str(primary_url))
    return {
        "id": str(row["id"]),
        "artisan_id": str(row["artisan_id"]),
        "material_category": str(row["material_category"]),
        "quantity": qty,
        "original_quantity": qty,
        "unit": str(row["unit"]),
        "condition": str(row["condition"]),
        "location": str(row["location"]),
        "latitude": float(row["latitude"]) if row.get("latitude") is not None else None,
        "longitude": float(row["longitude"]) if row.get("longitude") is not None else None,
        "pincode": row.get("pincode") or None,
        "locality": row.get("locality") or None,
        "sub_locality": row.get("sub_locality") or None,
        "city": row.get("city") or None,
        "state": row.get("state") or None,
        "colour_type": row.get("colour_type") or None,
        "colours": [str(c) for c in (row.get("colours") or []) if c],
        "dominant_colour": row.get("dominant_colour") or None,
        "background_colour": row.get("background_colour") or None,
        "description": desc if desc else None,
        "image_url": primary_url,
        "image_urls": raw_urls,
        "available_quantity": float(
            row.get("available_quantity")
            if row.get("available_quantity") is not None
            else qty
        ),
        "reserved_quantity": float(row.get("reserved_quantity") or 0.0),
        "status": str(row.get("status") or "available"),
        "is_demo": bool(
            row.get("is_demo") is True
            or is_demo_artisan_id(str(row.get("artisan_id") or ""))
        ),
        "created_at": str(row.get("created_at") or ""),
        "updated_at": str(row.get("updated_at") or ""),
    }


def _get_artisan_public_name(artisan_id: str) -> str:
    demo_name = get_demo_account_name(artisan_id)
    if demo_name:
        return demo_name

    now = time.monotonic()
    cached = _ARTISAN_NAME_CACHE.get(artisan_id)
    if cached and cached[1] > now:
        return cached[0]

    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = (
                sb.table("artisans")
                .select("name")
                .eq("user_id", artisan_id)
                .limit(1)
                .execute()
            )
            rows = getattr(res, "data", None) or []
            if rows and rows[0].get("name"):
                name = str(rows[0]["name"]).strip()
                _ARTISAN_NAME_CACHE[artisan_id] = (name, now + 300.0)
                return name
        except Exception:
            pass
    _ARTISAN_NAME_CACHE[artisan_id] = ("Fellow Artisan", now + 60.0)
    return "Fellow Artisan"


def _is_missing_table_error(exc: Exception) -> bool:
    msg = str(exc)
    return "PGRST205" in msg or "Could not find the table" in msg


def _insert_material_record(record: Dict[str, Any]) -> Dict[str, Any]:
    if _supabase_enabled() and not _is_table_known_missing(TABLE_NAME):
        try:
            sb = get_supabase()
            res = sb.table(TABLE_NAME).insert(record).execute()
            rows = getattr(res, "data", None) or []
            if rows:
                return _normalize_row(rows[0])
        except Exception as e:
            if _is_missing_table_error(e):
                _mark_table_missing(TABLE_NAME)
                logger.warning(f"Supabase table {TABLE_NAME} missing (run SQL migrations); falling back to local store.")
            else:
                logger.error(f"Supabase insert into {TABLE_NAME} failed: {e}")
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Failed to save material report to database.",
                )

    # Local JSON fallback when Supabase is not configured
    items = _load_local_materials()
    items.insert(0, record)
    _save_local_materials(items)
    return _normalize_row(record)


def _fetch_artisan_materials(artisan_id: str) -> List[Dict[str, Any]]:
    if _supabase_enabled() and not _is_table_known_missing(TABLE_NAME):
        try:
            sb = get_supabase()
            res = (
                sb.table(TABLE_NAME)
                .select("*")
                .eq("artisan_id", artisan_id)
                .order("created_at", desc=True)
                .execute()
            )
            rows = getattr(res, "data", None) or []
            normalized = [_normalize_row(r) for r in rows]
            if not _demo_data_enabled():
                normalized = [r for r in normalized if not r.get("is_demo")]
            return normalized
        except Exception as e:
            if _is_missing_table_error(e):
                _mark_table_missing(TABLE_NAME)
                logger.warning(f"Supabase table {TABLE_NAME} missing; falling back to local store.")
            else:
                logger.error(f"Supabase select from {TABLE_NAME} failed: {e}")
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Failed to fetch material inventory from database.",
                )

    # Local JSON fallback when Supabase is not configured
    items = _load_local_materials()
    filtered = [
        _normalize_row(item)
        for item in items
        if str(item.get("artisan_id")) == artisan_id
    ]
    filtered.sort(key=lambda x: x.get("created_at", ""), reverse=True)
    return filtered


def _fetch_material_by_id(material_id: str) -> Optional[Dict[str, Any]]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = (
                sb.table(TABLE_NAME)
                .select("*")
                .eq("id", material_id)
                .limit(1)
                .execute()
            )
            rows = getattr(res, "data", None) or []
            return _normalize_row(rows[0]) if rows else None
        except Exception as e:
            if _is_missing_table_error(e):
                logger.warning(f"Supabase table {TABLE_NAME} missing; falling back to local store.")
            else:
                logger.error(f"Supabase fetch by id from {TABLE_NAME} failed: {e}")
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Failed to fetch material details from database.",
                )

    items = _load_local_materials()
    for item in items:
        if str(item.get("id")) == material_id:
            return _normalize_row(item)
    return None


def _update_material_record(
    material_id: str,
    updates: Dict[str, Any],
) -> Dict[str, Any]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = (
                sb.table(TABLE_NAME)
                .update(updates)
                .eq("id", material_id)
                .execute()
            )
            rows = getattr(res, "data", None) or []
            if rows:
                return _normalize_row(rows[0])
        except Exception as e:
            if _is_missing_table_error(e):
                logger.warning(f"Supabase table {TABLE_NAME} missing; falling back to local store.")
            else:
                logger.error(f"Supabase update on {TABLE_NAME} failed: {e}")
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Failed to update material report in database.",
                )

    items = _load_local_materials()
    for idx, item in enumerate(items):
        if str(item.get("id")) == material_id:
            items[idx] = {**item, **updates}
            _save_local_materials(items)
            return _normalize_row(items[idx])

    raise HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Material report not found.",
    )


def _delete_material_record(material_id: str) -> None:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            sb.table(TABLE_NAME).delete().eq("id", material_id).execute()
            return
        except Exception as e:
            if _is_missing_table_error(e):
                logger.warning(f"Supabase table {TABLE_NAME} missing; falling back to local store.")
            else:
                logger.error(f"Supabase delete on {TABLE_NAME} failed: {e}")
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Failed to delete material report from database.",
                )

    items = _load_local_materials()
    remaining = [item for item in items if str(item.get("id")) != material_id]
    _save_local_materials(remaining)


def _get_owned_material_or_raise(material_id: str, artisan_id: str) -> Dict[str, Any]:
    material = _fetch_material_by_id(material_id)
    if material is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Material report not found.",
        )
    if material["artisan_id"] != artisan_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You do not have permission to access this material report.",
        )
    return material


def _fetch_all_active_materials() -> List[Dict[str, Any]]:
    if _supabase_enabled() and not _is_table_known_missing(TABLE_NAME):
        try:
            sb = get_supabase()
            res = (
                sb.table(TABLE_NAME)
                .select("*")
                .in_("status", ["available", "partially_available"])
                .gt("available_quantity", 0)
                .order("updated_at", desc=True)
                .execute()
            )
            rows = getattr(res, "data", None) or []
            normalized = [_normalize_row(r) for r in rows]
            if not _demo_data_enabled():
                normalized = [r for r in normalized if not r.get("is_demo")]
            return normalized
        except Exception as e:
            if _is_missing_table_error(e):
                _mark_table_missing(TABLE_NAME)
                logger.warning(f"Supabase table {TABLE_NAME} missing; falling back to local store.")
            else:
                logger.error(f"Supabase select active materials from {TABLE_NAME} failed: {e}")
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Failed to fetch active materials for pooling.",
                )

    items = _load_local_materials()
    active: List[Dict[str, Any]] = []
    for item in items:
        norm = _normalize_row(item)
        if not _demo_data_enabled() and norm.get("is_demo"):
            continue
        if norm["status"] in ("available", "partially_available") and norm["available_quantity"] > 0:
            active.append(norm)
    active.sort(key=lambda x: x.get("updated_at", ""), reverse=True)
    return active


def _extract_area(raw_location: Optional[str]) -> str:
    cleaned = (raw_location or "").strip()
    if not cleaned:
        return "Location not specified"
    # Use the primary locality/area segment (e.g. "Dharavi, Mumbai" -> "Dharavi")
    first_part = cleaned.split(",")[0].strip()
    return first_part if first_part else "Location not specified"


def _make_pool_id(
    category: str,
    area: str,
    condition: str,
    unit: str,
    colour_key: str = "",
) -> str:
    raw = f"{category}|{area.lower()}|{condition}|{unit}|{colour_key.lower()}".encode("utf-8")
    return base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")


def _material_pool_colour_key(mat: Dict[str, Any]) -> str:
    ctype = (mat.get("colour_type") or "").strip()
    if not ctype:
        return "unspecified"
    if ctype == "Pure White":
        return "pure_white"
    if ctype == "Single Colour":
        dom = (mat.get("dominant_colour") or (mat.get("colours") or [""])[0] or "").strip()
        return f"single:{dom}"
    return ctype


def _contributor_label(index: int) -> str:
    if index < 26:
        return f"Artisan {chr(65 + index)}"
    return f"Artisan {index + 1}"


def _build_material_pools(
    materials: List[Dict[str, Any]],
    material_category: Optional[str] = None,
    location: Optional[str] = None,
    unit: Optional[str] = None,
    colour_type: Optional[str] = None,
    colour: Optional[str] = None,
) -> List[tuple[MaterialPoolSummary, List[PoolContributorItem]]]:
    groups: Dict[str, List[Dict[str, Any]]] = {}

    cat_filter = material_category.strip().lower() if material_category else None
    loc_filter = location.strip().lower() if location else None
    unit_filter = unit.strip().lower() if unit else None
    ctype_filter = colour_type.strip().lower() if colour_type else None
    colour_filter = colour.strip().lower() if colour else None

    for mat in materials:
        if cat_filter and mat["material_category"].lower() != cat_filter:
            continue
        if unit_filter and mat["unit"].lower() != unit_filter:
            continue
        if ctype_filter and (mat.get("colour_type") or "").lower() != ctype_filter:
            continue
        if colour_filter:
            mat_colours = [c.lower() for c in (mat.get("colours") or [])]
            dom = (mat.get("dominant_colour") or "").lower()
            bg = (mat.get("background_colour") or "").lower()
            if (
                colour_filter not in mat_colours
                and colour_filter != dom
                and colour_filter != bg
            ):
                continue

        area = _extract_area(mat.get("location"))
        if loc_filter and loc_filter not in area.lower() and loc_filter not in (mat.get("location") or "").lower():
            continue

        colour_key = _material_pool_colour_key(mat)
        pool_id = _make_pool_id(
            mat["material_category"],
            area,
            mat["condition"],
            mat["unit"],
            colour_key=colour_key,
        )
        groups.setdefault(pool_id, []).append(mat)

    pools: List[tuple[MaterialPoolSummary, List[PoolContributorItem]]] = []
    for pool_id, items in groups.items():
        first = items[0]
        area = _extract_area(first.get("location"))
        total_qty = round(sum(float(i["available_quantity"]) for i in items), 3)

        # Preserve privacy: map distinct artisan_ids to anonymized labels
        artisan_labels: Dict[str, str] = {}
        contributors: List[PoolContributorItem] = []
        condition_dist: Dict[str, int] = {}
        pool_colours: List[str] = []
        latest_updated = ""

        for item in items:
            aid = item["artisan_id"]
            if aid not in artisan_labels:
                artisan_labels[aid] = _contributor_label(len(artisan_labels))

            cond = item["condition"]
            condition_dist[cond] = condition_dist.get(cond, 0) + 1

            for c in item.get("colours") or []:
                if c not in pool_colours:
                    pool_colours.append(c)

            upd = item.get("updated_at") or item.get("created_at") or ""
            if upd > latest_updated:
                latest_updated = upd

            contributors.append(
                PoolContributorItem(
                    contributor_label=artisan_labels[aid],
                    available_quantity=float(item["available_quantity"]),
                    unit=item["unit"],
                    condition=cond,
                    general_location=area,
                    colour_type=item.get("colour_type"),
                    colours=list(item.get("colours") or []),
                    dominant_colour=item.get("dominant_colour"),
                    background_colour=item.get("background_colour"),
                    updated_at=upd,
                )
            )

        summary = MaterialPoolSummary(
            pool_id=pool_id,
            material_category=first["material_category"],
            area=area,
            condition=first["condition"],
            unit=first["unit"],
            colour_type=first.get("colour_type"),
            colours=pool_colours,
            dominant_colour=first.get("dominant_colour"),
            total_available_quantity=total_qty,
            contributor_count=len(artisan_labels),
            listing_count=len(items),
            condition_distribution=condition_dist,
            last_updated_at=latest_updated,
            contributors_preview=contributors[:3],
            is_demo=any(bool(item.get("is_demo")) for item in items),
        )
        pools.append((summary, contributors))

    pools.sort(key=lambda p: p[0].total_available_quantity, reverse=True)
    return pools


@router.post(
    "/materials",
    response_model=CircularMaterialCreateResponse,
    status_code=status.HTTP_201_CREATED,
)
def report_material(
    payload: CircularMaterialCreateRequest,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Report leftover craft material generated during manufacturing."""
    material_id = str(uuid.uuid4())
    now_iso = datetime.now(timezone.utc).isoformat()
    resolved_urls = _process_optional_images(
        material_id=material_id,
        image_base64=payload.image_base64,
        images_base64=payload.images_base64,
        image_url=payload.image_url,
    )
    norm_ctype, norm_colours, norm_dom, norm_bg = _normalize_colour_payload(
        payload.colour_type,
        payload.colours,
        payload.dominant_colour,
        payload.background_colour,
    )

    record: Dict[str, Any] = {
        "id": material_id,
        "artisan_id": artisan_id,
        "material_category": payload.material_category,
        "quantity": float(payload.quantity),
        "unit": payload.unit,
        "condition": payload.condition,
        "location": payload.location,
        "latitude": payload.latitude,
        "longitude": payload.longitude,
        "pincode": payload.pincode.strip() if payload.pincode else None,
        "locality": payload.locality.strip() if payload.locality else None,
        "sub_locality": payload.sub_locality.strip() if payload.sub_locality else None,
        "city": payload.city.strip() if payload.city else None,
        "state": payload.state.strip() if payload.state else None,
        "colour_type": norm_ctype,
        "colours": norm_colours,
        "dominant_colour": norm_dom,
        "background_colour": norm_bg,
        "description": payload.description or "",
        "image_url": resolved_urls[0] if resolved_urls else None,
        "image_urls": resolved_urls,
        "available_quantity": float(payload.quantity),
        "status": "available",
        "created_at": now_iso,
        "updated_at": now_iso,
    }

    saved = _insert_material_record(record)
    return CircularMaterialCreateResponse(
        success=True,
        message="Material reported successfully.",
        material=CircularMaterialResponse(**saved),
    )


@router.get(
    "/materials/my",
    response_model=CircularMaterialListResponse,
)
def get_my_materials(
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Fetch leftover materials reported by the authenticated artisan with pagination."""
    materials = _fetch_artisan_materials(artisan_id)
    total = len(materials)
    page = materials[offset : offset + limit]
    return CircularMaterialListResponse(
        materials=[CircularMaterialResponse(**m) for m in page],
        total=total,
        has_more=(offset + len(page)) < total,
    )


@router.get(
    "/materials/{material_id}",
    response_model=CircularMaterialResponse,
)
def get_material_detail(
    material_id: str,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Fetch a material report (owner view or public-safe active discovery view)."""
    material = _fetch_material_by_id(material_id)
    if material is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Material report not found.",
        )

    is_owner = material["artisan_id"] == artisan_id
    if not is_owner:
        is_active = (
            material["status"] in ("available", "partially_available")
            and float(material["available_quantity"]) > 0
        )
        if not is_active:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You do not have permission to access this material report.",
            )
        # Public-safe discovery view: hide raw owner ID & exact GPS coordinates
        public_name = _get_artisan_public_name(material["artisan_id"])
        return CircularMaterialResponse(
            **{
                **material,
                "artisan_id": "hidden",
                "latitude": None,
                "longitude": None,
                "location": material["location"],
                "is_owner": False,
                "contributor_name": public_name,
            }
        )

    return CircularMaterialResponse(**{**material, "is_owner": True})


@router.patch(
    "/materials/{material_id}",
    response_model=CircularMaterialUpdateResponse,
)
def update_material(
    material_id: str,
    payload: CircularMaterialUpdateRequest,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Update description, available quantity, or status of an artisan's material report."""
    existing = _get_owned_material_or_raise(material_id, artisan_id)
    original_qty = float(existing["original_quantity"])
    new_available = (
        float(payload.available_quantity)
        if payload.available_quantity is not None
        else float(existing["available_quantity"])
    )
    new_status = payload.status if payload.status is not None else existing["status"]

    if new_available > original_qty:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Available quantity cannot exceed original reported quantity.",
        )

    if payload.status == "fully_used":
        new_available = 0.0
        new_status = "fully_used"
    elif payload.status == "available" and new_available <= 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Available quantity must be greater than 0 to mark as available.",
        )
    elif payload.available_quantity is not None and payload.status != "unavailable":
        if new_available == 0:
            new_status = "fully_used"
        elif new_available < original_qty:
            new_status = "partially_available"
        else:
            new_status = "available"
    elif payload.status == "available" and 0 < new_available < original_qty:
        new_status = "partially_available"

    updates: Dict[str, Any] = {
        "available_quantity": new_available,
        "status": new_status,
        "updated_at": datetime.now(timezone.utc).isoformat(),
    }
    if payload.description is not None:
        updates["description"] = payload.description
    if (
        payload.colour_type is not None
        or payload.colours is not None
        or payload.dominant_colour is not None
        or payload.background_colour is not None
    ):
        norm_ctype, norm_colours, norm_dom, norm_bg = _normalize_colour_payload(
            payload.colour_type
            if payload.colour_type is not None
            else existing.get("colour_type"),
            payload.colours
            if payload.colours is not None
            else list(existing.get("colours") or []),
            payload.dominant_colour
            if payload.dominant_colour is not None
            else existing.get("dominant_colour"),
            payload.background_colour
            if payload.background_colour is not None
            else existing.get("background_colour"),
        )
        updates["colour_type"] = norm_ctype
        updates["colours"] = norm_colours
        updates["dominant_colour"] = norm_dom
        updates["background_colour"] = norm_bg

    updated = _update_material_record(material_id, updates)
    return CircularMaterialUpdateResponse(
        success=True,
        message="Material updated successfully.",
        material=CircularMaterialResponse(**updated),
    )


@router.delete(
    "/materials/{material_id}",
    response_model=CircularMaterialDeleteResponse,
)
def delete_material(
    material_id: str,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Delete a material report if it has no active exchange or reservation."""
    existing = _get_owned_material_or_raise(material_id, artisan_id)
    if existing["status"] in ("reserved", "claimed"):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Cannot delete a material report with an active exchange or reservation.",
        )
    _delete_material_record(material_id)
    return CircularMaterialDeleteResponse(
        success=True,
        message="Material report deleted.",
    )


@router.get(
    "/pools",
    response_model=MaterialPoolListResponse,
)
def list_material_pools(
    material_category: Optional[str] = Query(default=None),
    location: Optional[str] = Query(default=None),
    unit: Optional[str] = Query(default=None),
    colour_type: Optional[str] = Query(default=None),
    colour: Optional[str] = Query(default=None),
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Digitally aggregate active available materials into pools by category, area, condition, unit, and colour."""
    _ = artisan_id
    active = _fetch_all_active_materials()
    built = _build_material_pools(
        active,
        material_category=material_category,
        location=location,
        unit=unit,
        colour_type=colour_type,
        colour=colour,
    )
    summaries = [summary for summary, _ in built]
    return MaterialPoolListResponse(pools=summaries, total=len(summaries))


@router.get(
    "/pools/{pool_id}",
    response_model=MaterialPoolDetailResponse,
)
def get_material_pool_detail(
    pool_id: str,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Get digitally aggregated pool details with anonymized contributor breakdown."""
    _ = artisan_id
    active = _fetch_all_active_materials()
    built = _build_material_pools(active)
    for summary, contributors in built:
        if summary.pool_id == pool_id:
            return MaterialPoolDetailResponse(
                pool=summary,
                contributors=contributors,
            )
    raise HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Material pool not found.",
    )


class TranslateDescriptionRequest(BaseModel):
    text: str = Field(..., min_length=1, max_length=1000)


class TranslateDescriptionResponse(BaseModel):
    translated_text: str


@router.post(
    "/translate-description",
    response_model=TranslateDescriptionResponse,
)
def translate_description_to_english(
    payload: TranslateDescriptionRequest,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Translate an artisan's spoken description from any language into clear English."""
    _ = artisan_id
    text = payload.text.strip()
    if not text:
        return TranslateDescriptionResponse(translated_text="")

    if settings.GROQ_API_KEY:
        try:
            with httpx.Client(timeout=10.0) as client:
                res = client.post(
                    "https://api.groq.com/openai/v1/chat/completions",
                    headers={
                        "Authorization": f"Bearer {settings.GROQ_API_KEY}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "model": settings.GROQ_MODEL,
                        "messages": [
                            {
                                "role": "system",
                                "content": (
                                    "Translate the artisan's leftover textile material description "
                                    "from any language (Hindi, Hinglish, Marathi, Gujarati, etc.) "
                                    "into clear, natural English. Preserve all material, colour, "
                                    "size, and condition details accurately without inventing anything. "
                                    "Return ONLY the English translation."
                                ),
                            },
                            {"role": "user", "content": text},
                        ],
                        "temperature": 0.1,
                        "max_tokens": 250,
                    },
                )
                if res.status_code == 200:
                    body = res.json()
                    content = (
                        body.get("choices", [{}])[0]
                        .get("message", {})
                        .get("content", "")
                        .strip()
                    )
                    content = re.sub(r"<think>.*?</think>", "", content, flags=re.DOTALL).strip()
                    if content:
                        return TranslateDescriptionResponse(translated_text=content)
        except Exception as e:
            logger.warning(f"Description translation fallback to original text: {e}")

    return TranslateDescriptionResponse(translated_text=text)
