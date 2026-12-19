import json
import logging
import math
import threading
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

import httpx
from fastapi import APIRouter, Depends, Header, HTTPException, Query, status

from app.api.circular_exchange import (
    DATA_DIR,
    TABLE_NAME as MATERIALS_TABLE,
    _extract_area,
    _fetch_all_active_materials,
    _fetch_material_by_id,
    _get_artisan_public_name,
    _is_missing_table_error,
    _supabase_enabled,
    _update_material_record,
    get_current_artisan_id,
)
from app.services.circular_demo_seed import is_demo_artisan_id
from app.core.config import settings
from app.core.supabase import get_supabase
from app.schemas.circular_exchange import (
    ArtisanImpactResponse,
    CategoryBreakdownResponse,
    CategoryImpactItem,
    ExchangeCancelPayload,
    ExchangeConfirmReceiptPayload,
    ExchangeHandoverPayload,
    ExchangeReportIssuePayload,
    ExchangeRequestActionResponse,
    ExchangeRequestCreatePayload,
    ExchangeRequestListResponse,
    ExchangeRequestResponse,
    ExchangeTimelineEvent,
    LocalityImpactItem,
    MaterialExchangeActionResponse,
    MaterialExchangeListResponse,
    MaterialExchangeResponse,
    MonthlyImpactItem,
    MonthlyImpactResponse,
    NearbyLocalityGroup,
    NearbyMaterialItem,
    NearbyMaterialListResponse,
    PlatformImpactResponse,
    UnitQuantityTotal,
)

logger = logging.getLogger("hastkala.api.circular_exchange_coordination")

router = APIRouter(prefix="/api/circular-exchange", tags=["Circular Exchange Coordination"])

REQUESTS_TABLE = "circular_exchange_requests"
EXCHANGES_TABLE = "circular_exchange_exchanges"

LOCAL_REQUESTS_FILE = DATA_DIR / "circular_exchange_requests.json"
LOCAL_EXCHANGES_FILE = DATA_DIR / "circular_exchange_exchanges.json"

_LOCAL_LOCK = threading.Lock()

EXCHANGE_STATUS_LABELS = {
    "request_accepted": "Request Accepted",
    "handover_planned": "Handover Planned",
    "material_handed_over": "Material Handed Over",
    "awaiting_confirmation": "Awaiting Confirmation",
    "completed": "Completed",
    "cancelled": "Cancelled",
    "disputed": "Issue Reported",
}


def _now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _load_json_list(path: Path) -> List[Dict[str, Any]]:
    if not path.exists():
        return []
    try:
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
            return data if isinstance(data, list) else []
    except Exception as e:
        logger.error(f"Failed to load {path}: {e}")
        return []


def _save_json_list(path: Path, items: List[Dict[str, Any]]) -> None:
    try:
        with open(path, "w", encoding="utf-8") as f:
            json.dump(items, f, indent=2, ensure_ascii=False)
    except Exception as e:
        logger.error(f"Failed to save {path}: {e}")


def _require_admin_user(authorization: Optional[str] = Header(default=None)) -> str:
    """Verify Supabase Auth token and require role == 'admin'."""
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

    if not _supabase_enabled():
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin authorization required.",
        )

    role = ""
    uid = ""
    try:
        sb = get_supabase()
        user_resp = sb.auth.get_user(token)
        user = getattr(user_resp, "user", None)
        if user is not None:
            uid = str(getattr(user, "id", "") or "")
            meta = getattr(user, "user_metadata", None) or {}
            role = str(meta.get("role", "")).lower().strip()
    except Exception:
        try:
            url = f"{settings.SUPABASE_URL.rstrip('/')}/auth/v1/user"
            headers = {
                "Authorization": f"Bearer {token}",
                "apikey": settings.SUPABASE_SECRET_KEY,
            }
            with httpx.Client(timeout=8.0) as client:
                resp = client.get(url, headers=headers)
            if resp.status_code == 200:
                data = resp.json()
                uid = str(data.get("id") or "")
                meta = data.get("user_metadata") or {}
                role = str(meta.get("role", "")).lower().strip()
        except Exception:
            pass

    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired authentication token.",
        )
    if role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Administrator access required.",
        )
    return uid


# ─── Storage Helpers for Requests & Exchanges ─────────────────────────────────


def _is_missing_supabase_resource(exc: Exception) -> bool:
    msg = str(exc)
    return (
        _is_missing_table_error(exc)
        or "PGRST202" in msg
        or "Could not find the function" in msg
    )


def _insert_request(record: Dict[str, Any]) -> Dict[str, Any]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = sb.table(REQUESTS_TABLE).insert(record).execute()
            rows = getattr(res, "data", None) or []
            if rows:
                return rows[0]
            raise HTTPException(status_code=500, detail="Failed to create request.")
        except HTTPException:
            raise
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {REQUESTS_TABLE} missing; using local store.")

    with _LOCAL_LOCK:
        items = _load_json_list(LOCAL_REQUESTS_FILE)
        items.insert(0, record)
        _save_json_list(LOCAL_REQUESTS_FILE, items)
    return record


def _get_request_by_id(request_id: str) -> Optional[Dict[str, Any]]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = sb.table(REQUESTS_TABLE).select("*").eq("id", request_id).limit(1).execute()
            rows = getattr(res, "data", None) or []
            return rows[0] if rows else None
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {REQUESTS_TABLE} missing; using local store.")

    items = _load_json_list(LOCAL_REQUESTS_FILE)
    return next((r for r in items if str(r.get("id")) == request_id), None)


def _update_request(request_id: str, updates: Dict[str, Any]) -> Dict[str, Any]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = sb.table(REQUESTS_TABLE).update(updates).eq("id", request_id).execute()
            rows = getattr(res, "data", None) or []
            if rows:
                return rows[0]
            raise HTTPException(status_code=404, detail="Request not found.")
        except HTTPException:
            raise
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {REQUESTS_TABLE} missing; using local store.")

    with _LOCAL_LOCK:
        items = _load_json_list(LOCAL_REQUESTS_FILE)
        for i, item in enumerate(items):
            if str(item.get("id")) == request_id:
                items[i] = {**item, **updates}
                _save_json_list(LOCAL_REQUESTS_FILE, items)
                return items[i]
    raise HTTPException(status_code=404, detail="Request not found.")


def _fetch_requests(field: str, artisan_id: str) -> List[Dict[str, Any]]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = (
                sb.table(REQUESTS_TABLE)
                .select("*")
                .eq(field, artisan_id)
                .order("created_at", desc=True)
                .execute()
            )
            return getattr(res, "data", None) or []
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {REQUESTS_TABLE} missing; using local store.")

    items = _load_json_list(LOCAL_REQUESTS_FILE)
    filtered = [r for r in items if str(r.get(field)) == artisan_id]
    filtered.sort(key=lambda x: x.get("created_at", ""), reverse=True)
    return filtered


def _get_exchange_by_id(exchange_id: str) -> Optional[Dict[str, Any]]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = sb.table(EXCHANGES_TABLE).select("*").eq("id", exchange_id).limit(1).execute()
            rows = getattr(res, "data", None) or []
            return rows[0] if rows else None
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {EXCHANGES_TABLE} missing; using local store.")

    items = _load_json_list(LOCAL_EXCHANGES_FILE)
    return next((e for e in items if str(e.get("id")) == exchange_id), None)


def _get_exchange_by_request_id(request_id: str) -> Optional[Dict[str, Any]]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = sb.table(EXCHANGES_TABLE).select("*").eq("request_id", request_id).limit(1).execute()
            rows = getattr(res, "data", None) or []
            return rows[0] if rows else None
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {EXCHANGES_TABLE} missing; using local store.")

    items = _load_json_list(LOCAL_EXCHANGES_FILE)
    return next((e for e in items if str(e.get("request_id")) == request_id), None)


def _fetch_my_exchanges(artisan_id: str) -> List[Dict[str, Any]]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = (
                sb.table(EXCHANGES_TABLE)
                .select("*")
                .or_(f"provider_id.eq.{artisan_id},requester_id.eq.{artisan_id}")
                .order("updated_at", desc=True)
                .execute()
            )
            return getattr(res, "data", None) or []
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {EXCHANGES_TABLE} missing; using local store.")

    items = _load_json_list(LOCAL_EXCHANGES_FILE)
    filtered = [
        e
        for e in items
        if str(e.get("provider_id")) == artisan_id
        or str(e.get("requester_id")) == artisan_id
    ]
    filtered.sort(key=lambda x: x.get("updated_at", ""), reverse=True)
    return filtered


def _fetch_completed_exchanges(
    artisan_id: Optional[str] = None,
    start_date: Optional[str] = None,
    end_date: Optional[str] = None,
) -> List[Dict[str, Any]]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            query = sb.table(EXCHANGES_TABLE).select("*").eq("status", "completed")
            if artisan_id:
                query = query.or_(f"provider_id.eq.{artisan_id},requester_id.eq.{artisan_id}")
            if start_date:
                query = query.gte("updated_at", start_date)
            if end_date:
                query = query.lte("updated_at", end_date)
            res = query.execute()
            return getattr(res, "data", None) or []
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {EXCHANGES_TABLE} missing; using local store.")

    items = _load_json_list(LOCAL_EXCHANGES_FILE)
    out: List[Dict[str, Any]] = []
    for e in items:
        if e.get("status") != "completed":
            continue
        if artisan_id and str(e.get("provider_id")) != artisan_id and str(e.get("requester_id")) != artisan_id:
            continue
        upd = str(e.get("updated_at") or e.get("created_at") or "")
        if start_date and upd < start_date:
            continue
        if end_date and upd > end_date:
            continue
        out.append(e)
    return out


def _update_exchange(exchange_id: str, updates: Dict[str, Any]) -> Dict[str, Any]:
    if _supabase_enabled():
        try:
            sb = get_supabase()
            res = sb.table(EXCHANGES_TABLE).update(updates).eq("id", exchange_id).execute()
            rows = getattr(res, "data", None) or []
            if rows:
                return rows[0]
            raise HTTPException(status_code=404, detail="Exchange not found.")
        except HTTPException:
            raise
        except Exception as e:
            if not _is_missing_supabase_resource(e):
                raise
            logger.warning(f"Supabase table {EXCHANGES_TABLE} missing; using local store.")

    with _LOCAL_LOCK:
        items = _load_json_list(LOCAL_EXCHANGES_FILE)
        for i, item in enumerate(items):
            if str(item.get("id")) == exchange_id:
                items[i] = {**item, **updates}
                _save_json_list(LOCAL_EXCHANGES_FILE, items)
                return items[i]
    raise HTTPException(status_code=404, detail="Exchange not found.")


def _enrich_request(row: Dict[str, Any]) -> ExchangeRequestResponse:
    mat = _fetch_material_by_id(str(row["material_id"]))
    ex = _get_exchange_by_request_id(str(row["id"]))
    return ExchangeRequestResponse(
        id=str(row["id"]),
        material_id=str(row["material_id"]),
        material_category=mat["material_category"] if mat else "",
        general_location=_extract_area(mat["location"]) if mat else "",
        colour_type=mat.get("colour_type") if mat else None,
        colours=list(mat.get("colours") or []) if mat else [],
        dominant_colour=mat.get("dominant_colour") if mat else None,
        background_colour=mat.get("background_colour") if mat else None,
        provider_id=str(row["provider_id"]),
        requester_id=str(row["requester_id"]),
        provider_name=_get_artisan_public_name(str(row["provider_id"])),
        requester_name=_get_artisan_public_name(str(row["requester_id"])),
        requested_quantity=float(row["requested_quantity"]),
        unit=str(row["unit"]),
        message=row.get("message") or None,
        status=str(row["status"]),
        is_demo=bool(
            row.get("is_demo") is True
            or (mat and mat.get("is_demo"))
            or is_demo_artisan_id(str(row.get("provider_id") or ""))
        ),
        exchange_id=str(ex["id"]) if ex else None,
        created_at=str(row.get("created_at") or ""),
        updated_at=str(row.get("updated_at") or ""),
    )


def _enrich_exchange(row: Dict[str, Any], current_artisan_id: str) -> MaterialExchangeResponse:
    pid = str(row["provider_id"])
    rid = str(row["requester_id"])
    p_name = _get_artisan_public_name(pid)
    r_name = _get_artisan_public_name(rid)
    is_provider = pid == current_artisan_id
    raw_timeline = row.get("timeline") or []
    timeline = [ExchangeTimelineEvent(**ev) for ev in raw_timeline]
    st = str(row["status"])
    return MaterialExchangeResponse(
        id=str(row["id"]),
        request_id=str(row["request_id"]),
        material_id=str(row["material_id"]),
        material_category=str(row["material_category"]),
        agreed_quantity=float(row["agreed_quantity"]),
        unit=str(row["unit"]),
        general_location=_extract_area(row.get("general_location")),
        provider_id=pid,
        requester_id=rid,
        provider_name=p_name,
        requester_name=r_name,
        other_artisan_name=r_name if is_provider else p_name,
        user_role="provider" if is_provider else "requester",
        status=st,
        status_label=EXCHANGE_STATUS_LABELS.get(st, st),
        provider_confirmed_handover=bool(row.get("provider_confirmed_handover", False)),
        requester_confirmed_receipt=bool(row.get("requester_confirmed_receipt", False)),
        handover_note=row.get("handover_note") or None,
        issue_description=row.get("issue_description") or None,
        timeline=timeline,
        is_demo=bool(
            row.get("is_demo") is True
            or is_demo_artisan_id(pid)
            or is_demo_artisan_id(rid)
        ),
        created_at=str(row.get("created_at") or ""),
        updated_at=str(row.get("updated_at") or ""),
    )


# ─── Feature 04: Nearby Material Discovery & Interest Requests ────────────────


def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    """Calculate great-circle distance in kilometers between two GPS coordinates."""
    r = 6371.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    d_phi = math.radians(lat2 - lat1)
    d_lambda = math.radians(lng2 - lng1)
    a = (
        math.sin(d_phi / 2) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2) ** 2
    )
    return round(2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a)), 2)


@router.get("/nearby", response_model=NearbyMaterialListResponse)
def list_nearby_materials(
    lat: Optional[float] = Query(default=None, ge=-90, le=90),
    lng: Optional[float] = Query(default=None, ge=-180, le=180),
    radius_km: float = Query(default=10.0, gt=0, le=200),
    material_category: Optional[str] = Query(default=None),
    location: Optional[str] = Query(default=None),
    condition: Optional[str] = Query(default=None),
    unit: Optional[str] = Query(default=None),
    colour_type: Optional[str] = Query(default=None),
    colour: Optional[str] = Query(default=None),
    min_quantity: Optional[float] = Query(default=None, ge=0),
    max_quantity: Optional[float] = Query(default=None, ge=0),
    search: Optional[str] = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Discover active leftover materials from other artisans with geospatial distance & locality/PIN grouping."""
    active = _fetch_all_active_materials()

    cat_f = material_category.strip().lower() if material_category else None
    loc_f = location.strip().lower() if location else None
    cond_f = condition.strip().lower() if condition else None
    unit_f = unit.strip().lower() if unit else None
    ctype_f = colour_type.strip().lower() if colour_type else None
    colour_f = colour.strip().lower() if colour else None
    search_f = search.strip().lower() if search else None
    has_user_coords = lat is not None and lng is not None

    matched: List[tuple[NearbyMaterialItem, str]] = []
    for mat in active:
        # Exclude logged-in artisan's own listings
        if mat["artisan_id"] == artisan_id:
            continue

        avail = float(mat["available_quantity"])
        if avail <= 0:
            continue

        if cat_f and mat["material_category"].lower() != cat_f:
            continue
        if cond_f and mat["condition"].lower() != cond_f:
            continue
        if unit_f and mat["unit"].lower() != unit_f:
            continue
        if ctype_f and (mat.get("colour_type") or "").lower() != ctype_f:
            continue
        if colour_f:
            mat_colours = [c.lower() for c in (mat.get("colours") or [])]
            dom_c = (mat.get("dominant_colour") or "").lower()
            bg_c = (mat.get("background_colour") or "").lower()
            if colour_f not in mat_colours and colour_f != dom_c and colour_f != bg_c:
                continue
        if min_quantity is not None and avail < min_quantity:
            continue
        if max_quantity is not None and avail > max_quantity:
            continue

        mat_lat = mat.get("latitude")
        mat_lng = mat.get("longitude")
        distance_km: Optional[float] = None
        if has_user_coords:
            if mat_lat is None or mat_lng is None:
                if not mat.get("is_demo"):
                    continue
            else:
                distance_km = _haversine_km(lat, lng, float(mat_lat), float(mat_lng))
                if distance_km > radius_km:
                    continue

        locality = (mat.get("locality") or _extract_area(mat.get("location"))).strip()
        sub_locality = mat.get("sub_locality")
        pincode = mat.get("pincode")
        city = mat.get("city")
        state = mat.get("state")

        full_loc = " ".join(
            [p for p in [sub_locality, locality, pincode, city, state, mat.get("location")] if p]
        ).lower()
        if loc_f and loc_f not in full_loc:
            continue

        if search_f:
            haystack = " ".join(
                [
                    mat["material_category"],
                    mat.get("description") or "",
                    full_loc,
                    mat["condition"],
                    mat.get("colour_type") or "",
                    " ".join(mat.get("colours") or []),
                ]
            ).lower()
            if search_f not in haystack:
                continue

        general_loc = f"{locality} – PIN {pincode}" if pincode else locality
        item = NearbyMaterialItem(
            id=mat["id"],
            material_category=mat["material_category"],
            original_quantity=float(mat["original_quantity"]),
            available_quantity=avail,
            unit=mat["unit"],
            condition=mat["condition"],
            general_location=general_loc,
            locality=locality,
            sub_locality=sub_locality,
            pincode=pincode,
            city=city,
            state=state,
            distance_km=distance_km,
            colour_type=mat.get("colour_type"),
            colours=list(mat.get("colours") or []),
            dominant_colour=mat.get("dominant_colour"),
            background_colour=mat.get("background_colour"),
            description=mat.get("description"),
            image_url=mat.get("image_url"),
            image_urls=list(mat.get("image_urls") or []),
            status=mat["status"],
            is_demo=bool(mat.get("is_demo")),
            contributor_name=_get_artisan_public_name(mat["artisan_id"]),
            created_at=mat["created_at"],
            updated_at=mat["updated_at"],
        )
        matched.append((item, mat["artisan_id"]))

    if has_user_coords:
        matched.sort(
            key=lambda pair: (
                pair[0].distance_km if pair[0].distance_km is not None else 999999.0
            )
        )

    total = len(matched)
    paged = matched[offset : offset + limit]
    results = [pair[0] for pair in paged]

    # Group by (locality, pincode) — never by broad city name alone
    group_map: Dict[str, Dict[str, Any]] = {}
    for item, owner_id in paged:
        pin_key = (item.pincode or "").strip()
        loc_key = item.locality.strip().lower()
        gkey = f"{loc_key}|{pin_key}"
        if gkey not in group_map:
            group_map[gkey] = {
                "group_key": gkey,
                "locality": item.locality,
                "pincode": item.pincode,
                "distances": [],
                "totals_by_unit": {},
                "contributors": set(),
                "category_breakdown": {},
                "materials": [],
            }
        g = group_map[gkey]
        if item.distance_km is not None:
            g["distances"].append(item.distance_km)
        u = item.unit
        g["totals_by_unit"][u] = round(g["totals_by_unit"].get(u, 0.0) + item.available_quantity, 3)
        g["contributors"].add(owner_id)
        g["category_breakdown"][item.material_category] = g["category_breakdown"].get(item.material_category, 0) + 1
        g["materials"].append(item)

    groups: List[NearbyLocalityGroup] = []
    for g in group_map.values():
        min_dist = min(g["distances"]) if g["distances"] else None
        groups.append(
            NearbyLocalityGroup(
                group_key=g["group_key"],
                locality=g["locality"],
                pincode=g["pincode"],
                distance_km=min_dist,
                totals_by_unit=g["totals_by_unit"],
                contributor_count=len(g["contributors"]),
                listing_count=len(g["materials"]),
                category_breakdown=g["category_breakdown"],
                materials=g["materials"],
            )
        )
    if has_user_coords:
        groups.sort(
            key=lambda grp: (
                grp.distance_km if grp.distance_km is not None else 999999.0
            )
        )

    return NearbyMaterialListResponse(
        materials=results,
        groups=groups,
        total=total,
        has_more=(offset + len(results)) < total,
    )


@router.post(
    "/requests",
    response_model=ExchangeRequestActionResponse,
    status_code=status.HTTP_201_CREATED,
)
def create_exchange_request(
    payload: ExchangeRequestCreatePayload,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Send an interest request for a nearby material listing without deducting stock."""
    mat = _fetch_material_by_id(payload.material_id)
    if mat is None:
        raise HTTPException(status_code=404, detail="Material listing not found.")

    if mat["artisan_id"] == artisan_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="You cannot request material from your own listing.",
        )

    if mat["status"] not in ("available", "partially_available") or float(mat["available_quantity"]) <= 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This material listing is no longer available.",
        )

    if payload.requested_quantity > float(mat["available_quantity"]):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Requested quantity exceeds currently available quantity.",
        )

    now = _now_iso()
    record = {
        "id": str(uuid.uuid4()),
        "material_id": mat["id"],
        "provider_id": mat["artisan_id"],
        "requester_id": artisan_id,
        "requested_quantity": float(payload.requested_quantity),
        "unit": mat["unit"],
        "message": payload.message or "",
        "status": "pending",
        "created_at": now,
        "updated_at": now,
    }
    saved = _insert_request(record)
    return ExchangeRequestActionResponse(
        success=True,
        message="Interest request sent to the material owner.",
        request=_enrich_request(saved),
    )


@router.get("/requests/incoming", response_model=ExchangeRequestListResponse)
def get_incoming_requests(artisan_id: str = Depends(get_current_artisan_id)):
    rows = _fetch_requests("provider_id", artisan_id)
    reqs = [_enrich_request(r) for r in rows]
    return ExchangeRequestListResponse(requests=reqs, total=len(reqs))


@router.get("/requests/my", response_model=ExchangeRequestListResponse)
def get_my_requests(artisan_id: str = Depends(get_current_artisan_id)):
    rows = _fetch_requests("requester_id", artisan_id)
    reqs = [_enrich_request(r) for r in rows]
    return ExchangeRequestListResponse(requests=reqs, total=len(reqs))


@router.patch(
    "/requests/{request_id}/accept",
    response_model=ExchangeRequestActionResponse,
)
def accept_exchange_request(
    request_id: str,
    artisan_id: str = Depends(get_current_artisan_id),
):
    """Accept an incoming request atomically, reserving quantity and creating an exchange."""
    if _supabase_enabled():
        try:
            sb = get_supabase()
            rpc_res = sb.rpc(
                "accept_circular_exchange_request",
                {"p_request_id": request_id, "p_provider_id": artisan_id},
            ).execute()
            data = getattr(rpc_res, "data", None) or {}
            exchange_id = data.get("exchange_id") if isinstance(data, dict) else None
            updated_req = _get_request_by_id(request_id)
            if not updated_req:
                raise HTTPException(status_code=404, detail="Request not found.")
            return ExchangeRequestActionResponse(
                success=True,
                message="Request accepted and quantity reserved.",
                request=_enrich_request(updated_req),
                exchange_id=str(exchange_id) if exchange_id else None,
            )
        except HTTPException:
            raise
        except Exception as e:
            msg = str(e)
            if "REQUEST_NOT_FOUND" in msg:
                raise HTTPException(status_code=404, detail="Request not found.")
            if "FORBIDDEN" in msg:
                raise HTTPException(status_code=403, detail="Only the listing owner can accept requests.")
            if "REQUEST_NOT_PENDING" in msg:
                raise HTTPException(status_code=409, detail="Only pending requests can be accepted.")
            if "INSUFFICIENT_QUANTITY" in msg:
                raise HTTPException(status_code=409, detail="Insufficient available quantity to accept this request.")
            if _is_missing_supabase_resource(e):
                logger.warning("Supabase RPC accept_circular_exchange_request missing; falling back to local store.")
            else:
                logger.error(f"RPC accept_circular_exchange_request failed: {e}")
                raise HTTPException(status_code=500, detail="Failed to accept request.")

    # Atomic in-process fallback when Supabase is not configured
    with _LOCAL_LOCK:
        req = _get_request_by_id(request_id)
        if req is None:
            raise HTTPException(status_code=404, detail="Request not found.")
        if str(req["provider_id"]) != artisan_id:
            raise HTTPException(status_code=403, detail="Only the listing owner can accept requests.")
        if req["status"] != "pending":
            raise HTTPException(status_code=409, detail="Only pending requests can be accepted.")

        mat = _fetch_material_by_id(str(req["material_id"]))
        if mat is None:
            raise HTTPException(status_code=404, detail="Material listing not found.")

        req_qty = float(req["requested_quantity"])
        avail = float(mat["available_quantity"])
        reserved = float(mat.get("reserved_quantity") or 0.0)
        if mat["status"] not in ("available", "partially_available") or avail < req_qty:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Insufficient available quantity to accept this request.",
            )

        new_avail = round(avail - req_qty, 3)
        new_reserved = round(reserved + req_qty, 3)
        orig_qty = float(mat["original_quantity"])
        if new_avail == 0:
            new_mat_status = "reserved"
        elif new_avail < orig_qty:
            new_mat_status = "partially_available"
        else:
            new_mat_status = "available"

        now = _now_iso()
        _update_material_record(
            mat["id"],
            {
                "available_quantity": new_avail,
                "reserved_quantity": new_reserved,
                "status": new_mat_status,
                "updated_at": now,
            },
        )

        # Update request
        reqs = _load_json_list(LOCAL_REQUESTS_FILE)
        for i, r in enumerate(reqs):
            if str(r.get("id")) == request_id:
                reqs[i] = {**r, "status": "accepted", "updated_at": now}
                req = reqs[i]
                break
        _save_json_list(LOCAL_REQUESTS_FILE, reqs)

        # Create exchange
        exchange_id = str(uuid.uuid4())
        exchange_row = {
            "id": exchange_id,
            "request_id": request_id,
            "material_id": mat["id"],
            "provider_id": str(req["provider_id"]),
            "requester_id": str(req["requester_id"]),
            "material_category": mat["material_category"],
            "agreed_quantity": req_qty,
            "unit": mat["unit"],
            "general_location": mat["location"],
            "status": "request_accepted",
            "provider_confirmed_handover": False,
            "requester_confirmed_receipt": False,
            "handover_note": "",
            "issue_description": "",
            "timeline": [
                {
                    "status": "request_accepted",
                    "label": "Request Accepted",
                    "actor_role": "provider",
                    "note": "Quantity reserved for handover coordination.",
                    "timestamp": now,
                }
            ],
            "inventory_deducted": False,
            "created_at": now,
            "updated_at": now,
        }
        exchanges = _load_json_list(LOCAL_EXCHANGES_FILE)
        exchanges.insert(0, exchange_row)
        _save_json_list(LOCAL_EXCHANGES_FILE, exchanges)

    return ExchangeRequestActionResponse(
        success=True,
        message="Request accepted and quantity reserved.",
        request=_enrich_request(req),
        exchange_id=exchange_id,
    )


@router.patch(
    "/requests/{request_id}/reject",
    response_model=ExchangeRequestActionResponse,
)
def reject_exchange_request(
    request_id: str,
    artisan_id: str = Depends(get_current_artisan_id),
):
    req = _get_request_by_id(request_id)
    if req is None:
        raise HTTPException(status_code=404, detail="Request not found.")
    if str(req["provider_id"]) != artisan_id:
        raise HTTPException(status_code=403, detail="Only the listing owner can reject requests.")
    if req["status"] != "pending":
        raise HTTPException(status_code=409, detail="Only pending requests can be rejected.")

    updated = _update_request(request_id, {"status": "rejected", "updated_at": _now_iso()})
    return ExchangeRequestActionResponse(
        success=True,
        message="Request rejected.",
        request=_enrich_request(updated),
    )


@router.patch(
    "/requests/{request_id}/cancel",
    response_model=ExchangeRequestActionResponse,
)
def cancel_exchange_request(
    request_id: str,
    artisan_id: str = Depends(get_current_artisan_id),
):
    req = _get_request_by_id(request_id)
    if req is None:
        raise HTTPException(status_code=404, detail="Request not found.")
    if str(req["requester_id"]) != artisan_id:
        raise HTTPException(status_code=403, detail="Only the request creator can cancel this request.")
    if req["status"] != "pending":
        raise HTTPException(status_code=409, detail="Only pending requests can be cancelled.")

    updated = _update_request(request_id, {"status": "cancelled", "updated_at": _now_iso()})
    return ExchangeRequestActionResponse(
        success=True,
        message="Request cancelled.",
        request=_enrich_request(updated),
    )


# ─── Feature 05: Material Exchange Tracking ───────────────────────────────────


def _get_participant_exchange_or_raise(exchange_id: str, artisan_id: str) -> Dict[str, Any]:
    ex = _get_exchange_by_id(exchange_id)
    if ex is None:
        raise HTTPException(status_code=404, detail="Exchange not found.")
    if str(ex["provider_id"]) != artisan_id and str(ex["requester_id"]) != artisan_id:
        raise HTTPException(status_code=403, detail="You do not have access to this exchange.")
    return ex


@router.get("/exchanges/my", response_model=MaterialExchangeListResponse)
def list_my_exchanges(artisan_id: str = Depends(get_current_artisan_id)):
    rows = _fetch_my_exchanges(artisan_id)
    exchanges = [_enrich_exchange(r, artisan_id) for r in rows]
    return MaterialExchangeListResponse(exchanges=exchanges, total=len(exchanges))


@router.get("/exchanges/{exchange_id}", response_model=MaterialExchangeResponse)
def get_exchange_detail(
    exchange_id: str,
    artisan_id: str = Depends(get_current_artisan_id),
):
    ex = _get_participant_exchange_or_raise(exchange_id, artisan_id)
    return _enrich_exchange(ex, artisan_id)


@router.patch(
    "/exchanges/{exchange_id}/handover",
    response_model=MaterialExchangeActionResponse,
)
def update_exchange_handover(
    exchange_id: str,
    payload: ExchangeHandoverPayload,
    artisan_id: str = Depends(get_current_artisan_id),
):
    ex = _get_participant_exchange_or_raise(exchange_id, artisan_id)
    current_status = ex["status"]
    is_provider = str(ex["provider_id"]) == artisan_id
    actor_role = "provider" if is_provider else "requester"

    if current_status in ("completed", "cancelled", "disputed"):
        raise HTTPException(
            status_code=409,
            detail=f"Cannot update handover when exchange is {current_status}.",
        )

    now = _now_iso()
    timeline = list(ex.get("timeline") or [])

    if payload.action == "plan_handover":
        if current_status != "request_accepted":
            raise HTTPException(
                status_code=409,
                detail="Handover can only be planned from Request Accepted status.",
            )
        new_status = "handover_planned"
        timeline.append(
            {
                "status": "handover_planned",
                "label": "Handover Planned",
                "actor_role": actor_role,
                "note": payload.note or "Handover arrangement confirmed.",
                "timestamp": now,
            }
        )
        updates = {
            "status": new_status,
            "handover_note": payload.note or ex.get("handover_note") or "",
            "timeline": timeline,
            "updated_at": now,
        }
        updated = _update_exchange(exchange_id, updates)
        return MaterialExchangeActionResponse(
            success=True,
            message="Handover plan updated.",
            exchange=_enrich_exchange(updated, artisan_id),
        )

    # action == "mark_handed_over"
    if not is_provider:
        raise HTTPException(
            status_code=403,
            detail="Only the material provider can mark material as handed over.",
        )
    if current_status not in ("request_accepted", "handover_planned"):
        raise HTTPException(
            status_code=409,
            detail="Material handover cannot be marked from the current status.",
        )

    timeline.append(
        {
            "status": "material_handed_over",
            "label": "Material Handed Over",
            "actor_role": "provider",
            "note": payload.note or "Provider confirmed physical handover.",
            "timestamp": now,
        }
    )
    timeline.append(
        {
            "status": "awaiting_confirmation",
            "label": "Awaiting Receipt Confirmation",
            "actor_role": "system",
            "note": "Waiting for requester to confirm receipt.",
            "timestamp": now,
        }
    )
    updates = {
        "status": "awaiting_confirmation",
        "provider_confirmed_handover": True,
        "handover_note": payload.note or ex.get("handover_note") or "",
        "timeline": timeline,
        "updated_at": now,
    }
    updated = _update_exchange(exchange_id, updates)
    return MaterialExchangeActionResponse(
        success=True,
        message="Handover marked. Awaiting requester confirmation.",
        exchange=_enrich_exchange(updated, artisan_id),
    )


@router.patch(
    "/exchanges/{exchange_id}/confirm-receipt",
    response_model=MaterialExchangeActionResponse,
)
def confirm_exchange_receipt(
    exchange_id: str,
    payload: ExchangeConfirmReceiptPayload,
    artisan_id: str = Depends(get_current_artisan_id),
):
    ex = _get_participant_exchange_or_raise(exchange_id, artisan_id)
    if str(ex["requester_id"]) != artisan_id:
        raise HTTPException(
            status_code=403,
            detail="Only the material requester can confirm receipt.",
        )
    if ex["status"] in ("cancelled", "disputed"):
        raise HTTPException(
            status_code=409,
            detail=f"Cannot confirm receipt when exchange is {ex['status']}.",
        )
    if ex["status"] == "completed":
        # Idempotent: prevent duplicate inventory deduction
        return MaterialExchangeActionResponse(
            success=True,
            message="Exchange is already completed.",
            exchange=_enrich_exchange(ex, artisan_id),
        )
    if not bool(ex.get("provider_confirmed_handover", False)) or ex["status"] not in (
        "material_handed_over",
        "awaiting_confirmation",
    ):
        raise HTTPException(
            status_code=409,
            detail="Provider must mark material as handed over before receipt can be confirmed.",
        )

    now = _now_iso()
    timeline = list(ex.get("timeline") or [])
    timeline.append(
        {
            "status": "completed",
            "label": "Receipt Confirmed & Completed",
            "actor_role": "requester",
            "note": payload.note or "Requester confirmed receipt of material.",
            "timestamp": now,
        }
    )

    # Deduct reserved quantity once using inventory_deducted guard
    if not bool(ex.get("inventory_deducted", False)):
        mat = _fetch_material_by_id(str(ex["material_id"]))
        if mat is not None:
            agreed = float(ex["agreed_quantity"])
            new_reserved = max(0.0, round(float(mat.get("reserved_quantity") or 0.0) - agreed, 3))
            avail = float(mat["available_quantity"])
            orig = float(mat["original_quantity"])
            if avail == 0 and new_reserved == 0:
                new_mat_status = "fully_used"
            elif avail == 0:
                new_mat_status = "reserved"
            elif avail < orig:
                new_mat_status = "partially_available"
            else:
                new_mat_status = "available"
            _update_material_record(
                mat["id"],
                {
                    "reserved_quantity": new_reserved,
                    "status": new_mat_status,
                    "updated_at": now,
                },
            )

    _update_request(str(ex["request_id"]), {"status": "completed", "updated_at": now})
    updated = _update_exchange(
        exchange_id,
        {
            "status": "completed",
            "requester_confirmed_receipt": True,
            "inventory_deducted": True,
            "timeline": timeline,
            "updated_at": now,
        },
    )
    return MaterialExchangeActionResponse(
        success=True,
        message="Receipt confirmed. Exchange completed!",
        exchange=_enrich_exchange(updated, artisan_id),
    )


@router.patch(
    "/exchanges/{exchange_id}/cancel",
    response_model=MaterialExchangeActionResponse,
)
def cancel_exchange(
    exchange_id: str,
    payload: ExchangeCancelPayload,
    artisan_id: str = Depends(get_current_artisan_id),
):
    ex = _get_participant_exchange_or_raise(exchange_id, artisan_id)
    if ex["status"] in ("completed", "cancelled"):
        raise HTTPException(
            status_code=409,
            detail=f"Exchange is already {ex['status']}.",
        )
    if bool(ex.get("provider_confirmed_handover", False)):
        raise HTTPException(
            status_code=409,
            detail="Cannot cancel after material has been handed over.",
        )

    now = _now_iso()
    actor_role = "provider" if str(ex["provider_id"]) == artisan_id else "requester"
    timeline = list(ex.get("timeline") or [])
    timeline.append(
        {
            "status": "cancelled",
            "label": "Exchange Cancelled",
            "actor_role": actor_role,
            "note": payload.reason or "Exchange cancelled before handover.",
            "timestamp": now,
        }
    )

    # Release reserved quantity back to available_quantity
    if not bool(ex.get("inventory_deducted", False)):
        mat = _fetch_material_by_id(str(ex["material_id"]))
        if mat is not None:
            agreed = float(ex["agreed_quantity"])
            orig = float(mat["original_quantity"])
            new_reserved = max(0.0, round(float(mat.get("reserved_quantity") or 0.0) - agreed, 3))
            new_avail = min(orig, round(float(mat["available_quantity"]) + agreed, 3))
            new_mat_status = "available" if new_avail >= orig else "partially_available"
            _update_material_record(
                mat["id"],
                {
                    "available_quantity": new_avail,
                    "reserved_quantity": new_reserved,
                    "status": new_mat_status,
                    "updated_at": now,
                },
            )

    _update_request(str(ex["request_id"]), {"status": "cancelled", "updated_at": now})
    updated = _update_exchange(
        exchange_id,
        {
            "status": "cancelled",
            "timeline": timeline,
            "updated_at": now,
        },
    )
    return MaterialExchangeActionResponse(
        success=True,
        message="Exchange cancelled and reserved quantity released.",
        exchange=_enrich_exchange(updated, artisan_id),
    )


@router.post(
    "/exchanges/{exchange_id}/report-issue",
    response_model=MaterialExchangeActionResponse,
)
def report_exchange_issue(
    exchange_id: str,
    payload: ExchangeReportIssuePayload,
    artisan_id: str = Depends(get_current_artisan_id),
):
    ex = _get_participant_exchange_or_raise(exchange_id, artisan_id)
    if ex["status"] in ("completed", "cancelled"):
        raise HTTPException(
            status_code=409,
            detail=f"Cannot report an issue on a {ex['status']} exchange.",
        )

    now = _now_iso()
    actor_role = "provider" if str(ex["provider_id"]) == artisan_id else "requester"
    timeline = list(ex.get("timeline") or [])
    timeline.append(
        {
            "status": "disputed",
            "label": "Issue Reported",
            "actor_role": actor_role,
            "note": payload.description.strip(),
            "timestamp": now,
        }
    )

    updated = _update_exchange(
        exchange_id,
        {
            "status": "disputed",
            "issue_description": payload.description.strip(),
            "timeline": timeline,
            "updated_at": now,
        },
    )
    return MaterialExchangeActionResponse(
        success=True,
        message="Issue reported. Automatic completion is paused.",
        exchange=_enrich_exchange(updated, artisan_id),
    )


# ─── Feature 06: Textile Waste Impact Dashboard ───────────────────────────────


def _aggregate_unit_totals(exchanges: List[Dict[str, Any]]) -> List[UnitQuantityTotal]:
    by_unit: Dict[str, float] = {}
    for ex in exchanges:
        u = str(ex["unit"])
        by_unit[u] = round(by_unit.get(u, 0.0) + float(ex["agreed_quantity"]), 3)
    return [UnitQuantityTotal(unit=u, total_quantity=q) for u, q in sorted(by_unit.items())]


def _aggregate_categories(exchanges: List[Dict[str, Any]]) -> List[CategoryImpactItem]:
    grouped: Dict[tuple[str, str], Dict[str, Any]] = {}
    for ex in exchanges:
        key = (str(ex["material_category"]), str(ex["unit"]))
        entry = grouped.setdefault(key, {"qty": 0.0, "count": 0})
        entry["qty"] = round(entry["qty"] + float(ex["agreed_quantity"]), 3)
        entry["count"] += 1
    out = [
        CategoryImpactItem(
            material_category=cat,
            unit=unit,
            total_quantity=vals["qty"],
            exchange_count=vals["count"],
        )
        for (cat, unit), vals in grouped.items()
    ]
    out.sort(key=lambda x: x.total_quantity, reverse=True)
    return out


@router.get("/impact/my", response_model=ArtisanImpactResponse)
def get_my_impact(
    start_date: Optional[str] = Query(default=None),
    end_date: Optional[str] = Query(default=None),
    artisan_id: str = Depends(get_current_artisan_id),
):
    completed = _fetch_completed_exchanges(
        artisan_id=artisan_id,
        start_date=start_date,
        end_date=end_date,
    )
    shared = [e for e in completed if str(e["provider_id"]) == artisan_id]
    received = [e for e in completed if str(e["requester_id"]) == artisan_id]

    return ArtisanImpactResponse(
        completed_exchanges=len(completed),
        materials_reused=_aggregate_unit_totals(completed),
        materials_shared=_aggregate_unit_totals(shared),
        materials_received=_aggregate_unit_totals(received),
        categories=_aggregate_categories(completed),
        has_demo_data=any(
            bool(e.get("is_demo")) or is_demo_artisan_id(str(e.get("provider_id") or ""))
            for e in completed
        ),
    )


@router.get("/impact/categories", response_model=CategoryBreakdownResponse)
def get_impact_categories(
    start_date: Optional[str] = Query(default=None),
    end_date: Optional[str] = Query(default=None),
    artisan_id: str = Depends(get_current_artisan_id),
):
    completed = _fetch_completed_exchanges(
        artisan_id=artisan_id,
        start_date=start_date,
        end_date=end_date,
    )
    return CategoryBreakdownResponse(
        categories=_aggregate_categories(completed),
        total_completed_exchanges=len(completed),
    )


@router.get("/impact/monthly", response_model=MonthlyImpactResponse)
def get_impact_monthly(
    start_date: Optional[str] = Query(default=None),
    end_date: Optional[str] = Query(default=None),
    artisan_id: str = Depends(get_current_artisan_id),
):
    completed = _fetch_completed_exchanges(
        artisan_id=artisan_id,
        start_date=start_date,
        end_date=end_date,
    )
    grouped: Dict[tuple[str, str], Dict[str, Any]] = {}
    for ex in completed:
        ts = str(ex.get("updated_at") or ex.get("created_at") or "")
        month = ts[:7] if len(ts) >= 7 else "Unknown"
        key = (month, str(ex["unit"]))
        entry = grouped.setdefault(key, {"qty": 0.0, "count": 0})
        entry["qty"] = round(entry["qty"] + float(ex["agreed_quantity"]), 3)
        entry["count"] += 1

    monthly = [
        MonthlyImpactItem(
            month=m,
            unit=u,
            total_quantity=vals["qty"],
            exchange_count=vals["count"],
        )
        for (m, u), vals in sorted(grouped.items())
    ]
    return MonthlyImpactResponse(
        monthly=monthly,
        total_completed_exchanges=len(completed),
    )


@router.get("/impact/platform", response_model=PlatformImpactResponse)
def get_platform_impact(
    start_date: Optional[str] = Query(default=None),
    end_date: Optional[str] = Query(default=None),
    admin_id: str = Depends(_require_admin_user),
):
    _ = admin_id
    completed = _fetch_completed_exchanges(
        artisan_id=None,
        start_date=start_date,
        end_date=end_date,
    )
    artisans = set()
    categories = set()
    localities: Dict[str, int] = {}

    for ex in completed:
        artisans.add(str(ex["provider_id"]))
        artisans.add(str(ex["requester_id"]))
        categories.add(str(ex["material_category"]))
        area = _extract_area(ex.get("general_location"))
        localities[area] = localities.get(area, 0) + 1

    geo = [
        LocalityImpactItem(locality=loc, exchange_count=cnt)
        for loc, cnt in sorted(localities.items(), key=lambda x: x[1], reverse=True)
    ]

    return PlatformImpactResponse(
        total_completed_exchanges=len(completed),
        participating_artisans=len(artisans),
        categories_exchanged_count=len(categories),
        materials_reused=_aggregate_unit_totals(completed),
        top_categories=_aggregate_categories(completed),
        geographic_distribution=geo,
    )
