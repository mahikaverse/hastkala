import base64
import json
import logging
import os
import threading
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.api import circular_exchange as ce_module
from app.api.circular_exchange import (
    _extract_area,
    _fetch_all_active_materials,
    _fetch_material_by_id,
    _get_artisan_public_name,
    _is_table_known_missing,
    _mark_table_missing,
    get_current_artisan_id,
)
from app.api.circular_exchange_coordination import (
    _get_exchange_by_request_id,
    _get_request_by_id,
    _haversine_km,
    _insert_request,
    _is_missing_supabase_resource,
    _update_request,
    accept_exchange_request,
)
from app.core.supabase import get_supabase
from app.schemas.circular_exchange import NearbyMaterialItem
from app.schemas.circular_exchange_buyer import (
    BulkCartAreaGroup,
    BulkCartItemCreatePayload,
    BulkCartItemResponse,
    BulkCartItemUpdatePayload,
    BulkCartResponse,
    BulkCartSubmitPayload,
    BulkRequestItemResponse,
    BulkSourcingRequestListResponse,
    BulkSourcingRequestResponse,
    BuyerAreaGroupDetailResponse,
    BuyerAreaGroupListResponse,
    BuyerAreaGroupSummary,
    BuyerCategoryUnitBreakdown,
    BuyerDashboardSummary,
    NegotiationActionPayload,
    NegotiationCreatePayload,
    NegotiationListResponse,
    NegotiationMessage,
    NegotiationResponse,
    SavedGroupCreatePayload,
    SavedGroupListResponse,
    SavedGroupResponse,
)

logger = logging.getLogger(__name__)

router = APIRouter(
    prefix="/api/circular-exchange/buyer",
    tags=["Circular Exchange Bulk Buyer"],
)

_DATA_DIR = Path(__file__).resolve().parent.parent.parent / "data"
_SAVED_GROUPS_FILE = _DATA_DIR / "circular_exchange_saved_groups.json"
_CART_ITEMS_FILE = _DATA_DIR / "circular_exchange_bulk_cart.json"
_BULK_REQUESTS_FILE = _DATA_DIR / "circular_exchange_bulk_requests.json"
_BULK_ITEMS_FILE = _DATA_DIR / "circular_exchange_bulk_request_items.json"
_NEGOTIATIONS_FILE = _DATA_DIR / "circular_exchange_negotiations.json"
_LOCK = threading.Lock()

_T_SAVED = "circular_exchange_saved_groups"
_T_CART = "circular_exchange_bulk_cart_items"
_T_BULK_REQ = "circular_exchange_bulk_requests"
_T_BULK_ITEMS = "circular_exchange_bulk_request_items"
_T_NEGOTIATIONS = "circular_exchange_negotiations"


def _now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _load_json(path: Path) -> List[Dict[str, Any]]:
    if not path.exists():
        return []
    try:
        with path.open("r", encoding="utf-8") as f:
            data = json.load(f)
            return data if isinstance(data, list) else []
    except Exception:
        return []


def _save_json(path: Path, items: List[Dict[str, Any]]) -> None:
    os.makedirs(path.parent, exist_ok=True)
    with path.open("w", encoding="utf-8") as f:
        json.dump(items, f, indent=2)


def _sb_select(table: str, eq_filters: Optional[Dict[str, str]] = None) -> Optional[List[Dict[str, Any]]]:
    if not ce_module._supabase_enabled() or _is_table_known_missing(table):
        return None
    try:
        q = get_supabase().table(table).select("*")
        for k, v in (eq_filters or {}).items():
            q = q.eq(k, v)
        res = q.execute()
        return list(res.data or [])
    except Exception as exc:
        if _is_missing_supabase_resource(exc):
            _mark_table_missing(table)
            return None
        logger.warning("Supabase select on %s failed: %s", table, exc)
        return None


def _sb_insert(table: str, record: Dict[str, Any]) -> Optional[Dict[str, Any]]:
    if not ce_module._supabase_enabled() or _is_table_known_missing(table):
        return None
    try:
        res = get_supabase().table(table).insert(record).execute()
        if res.data:
            return dict(res.data[0])
        return record
    except Exception as exc:
        if _is_missing_supabase_resource(exc):
            _mark_table_missing(table)
            return None
        raise


def _sb_update(table: str, row_id: str, updates: Dict[str, Any]) -> Optional[Dict[str, Any]]:
    if not ce_module._supabase_enabled() or _is_table_known_missing(table):
        return None
    try:
        res = get_supabase().table(table).update(updates).eq("id", row_id).execute()
        if res.data:
            return dict(res.data[0])
        return None
    except Exception as exc:
        if _is_missing_supabase_resource(exc):
            _mark_table_missing(table)
            return None
        raise


def _sb_delete(table: str, eq_filters: Dict[str, str]) -> bool:
    if not ce_module._supabase_enabled() or _is_table_known_missing(table):
        return False
    try:
        q = get_supabase().table(table).delete()
        for k, v in eq_filters.items():
            q = q.eq(k, v)
        q.execute()
        return True
    except Exception as exc:
        if _is_missing_supabase_resource(exc):
            _mark_table_missing(table)
            return False
        raise


def _encode_group_id(group_key: str) -> str:
    return base64.urlsafe_b64encode(group_key.encode("utf-8")).decode("ascii").rstrip("=")


def _decode_group_id(group_id: str) -> str:
    padded = group_id + "=" * (-len(group_id) % 4)
    try:
        return base64.urlsafe_b64decode(padded.encode("ascii")).decode("utf-8")
    except Exception:
        return group_id


def _load_saved_groups(buyer_id: str) -> List[Dict[str, Any]]:
    sb = _sb_select(_T_SAVED, {"buyer_id": buyer_id})
    if sb is not None:
        return sb
    with _LOCK:
        return [r for r in _load_json(_SAVED_GROUPS_FILE) if r.get("buyer_id") == buyer_id]


def _load_cart_rows(buyer_id: str) -> List[Dict[str, Any]]:
    sb = _sb_select(_T_CART, {"buyer_id": buyer_id})
    if sb is not None:
        return sb
    with _LOCK:
        return [r for r in _load_json(_CART_ITEMS_FILE) if r.get("buyer_id") == buyer_id]


def _load_negotiations_for_user(user_id: str) -> List[Dict[str, Any]]:
    sb_all = _sb_select(_T_NEGOTIATIONS)
    if sb_all is not None:
        rows = [
            r
            for r in sb_all
            if r.get("buyer_id") == user_id or r.get("seller_id") == user_id
        ]
    else:
        with _LOCK:
            rows = [
                r
                for r in _load_json(_NEGOTIATIONS_FILE)
                if r.get("buyer_id") == user_id or r.get("seller_id") == user_id
            ]
    rows.sort(key=lambda r: r.get("updated_at") or "", reverse=True)
    return rows


def _filter_buyer_materials(
    buyer_id: str,
    lat: Optional[float] = None,
    lng: Optional[float] = None,
    radius_km: Optional[float] = None,
    material_category: Optional[str] = None,
    colour_type: Optional[str] = None,
    colour: Optional[str] = None,
    condition: Optional[str] = None,
    unit: Optional[str] = None,
    min_quantity: Optional[float] = None,
    max_quantity: Optional[float] = None,
    pincode: Optional[str] = None,
    locality: Optional[str] = None,
    search: Optional[str] = None,
) -> List[tuple[Dict[str, Any], NearbyMaterialItem]]:
    active = _fetch_all_active_materials()
    cat_f = material_category.strip().lower() if material_category else None
    ctype_f = colour_type.strip().lower() if colour_type else None
    colour_f = colour.strip().lower() if colour else None
    cond_f = condition.strip().lower() if condition else None
    unit_f = unit.strip().lower() if unit else None
    pin_f = pincode.strip().lower() if pincode else None
    loc_f = locality.strip().lower() if locality else None
    search_f = search.strip().lower() if search else None
    has_coords = lat is not None and lng is not None

    matched: List[tuple[Dict[str, Any], NearbyMaterialItem]] = []
    for mat in active:
        if mat["artisan_id"] == buyer_id:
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
            mat_cols = [c.lower() for c in (mat.get("colours") or [])]
            dom = (mat.get("dominant_colour") or "").lower()
            bg = (mat.get("background_colour") or "").lower()
            if colour_f not in mat_cols and colour_f != dom and colour_f != bg:
                continue
        if min_quantity is not None and avail < min_quantity:
            continue
        if max_quantity is not None and avail > max_quantity:
            continue

        mat_pin = (mat.get("pincode") or "").strip()
        if pin_f and mat_pin.lower() != pin_f:
            continue

        mat_loc = (mat.get("locality") or _extract_area(mat.get("location"))).strip()
        if not mat_loc:
            mat_loc = "Location not specified"

        full_loc = " ".join(
            [
                p
                for p in [
                    mat.get("sub_locality"),
                    mat_loc,
                    mat_pin or None,
                    mat.get("city"),
                    mat.get("state"),
                    mat.get("location"),
                ]
                if p
            ]
        ).lower()
        if loc_f and loc_f not in full_loc:
            continue

        distance_km: Optional[float] = None
        if has_coords:
            mat_lat = mat.get("latitude")
            mat_lng = mat.get("longitude")
            if mat_lat is not None and mat_lng is not None:
                distance_km = _haversine_km(lat, lng, float(mat_lat), float(mat_lng))
                if radius_km is not None and distance_km > radius_km:
                    continue
            elif radius_km is not None and not mat.get("is_demo"):
                # If buyer explicitly filtered by GPS radius, skip non-demo listings without coordinates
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

        general_loc = f"{mat_loc} – {mat_pin}" if mat_pin else mat_loc
        item = NearbyMaterialItem(
            id=mat["id"],
            material_category=mat["material_category"],
            original_quantity=float(mat["original_quantity"]),
            available_quantity=avail,
            unit=mat["unit"],
            condition=mat["condition"],
            general_location=general_loc,
            locality=mat_loc,
            sub_locality=mat.get("sub_locality"),
            pincode=mat_pin or None,
            city=mat.get("city"),
            state=mat.get("state"),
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
        matched.append((mat, item))

    return matched


def _build_area_groups(
    matched: List[tuple[Dict[str, Any], NearbyMaterialItem]],
    saved_keys: set[str],
) -> List[tuple[BuyerAreaGroupSummary, List[NearbyMaterialItem]]]:
    buckets: Dict[str, Dict[str, Any]] = {}

    for raw_mat, item in matched:
        pin = (item.pincode or "").strip()
        loc = item.locality.strip() or "Location not specified"
        gkey = f"{loc.lower()}|{pin}"
        if gkey not in buckets:
            buckets[gkey] = {
                "group_key": gkey,
                "locality": loc,
                "pincode": pin or None,
                "distances": [],
                "sellers": set(),
                "totals_by_unit": {},
                "cat_unit": {},
                "cond_by_unit": {},
                "colour_by_unit": {},
                "items": [],
            }
        b = buckets[gkey]
        b["sellers"].add(raw_mat["artisan_id"])
        b["items"].append(item)
        if item.distance_km is not None:
            b["distances"].append(item.distance_km)

        u = item.unit
        qty = item.available_quantity
        b["totals_by_unit"][u] = round(b["totals_by_unit"].get(u, 0.0) + qty, 3)

        # Condition breakdown by unit
        cond_map = b["cond_by_unit"].setdefault(u, {})
        cond_map[item.condition] = round(cond_map.get(item.condition, 0.0) + qty, 3)

        # Colour breakdown by unit
        ctype_label = item.colour_type or "Unspecified"
        col_map = b["colour_by_unit"].setdefault(u, {})
        col_map[ctype_label] = round(col_map.get(ctype_label, 0.0) + qty, 3)

        # Category + Unit sub-breakdown
        cu_key = f"{item.materialCategory}|{u}" if hasattr(item, "materialCategory") else f"{item.material_category}|{u}"
        if cu_key not in b["cat_unit"]:
            b["cat_unit"][cu_key] = {
                "material_category": item.material_category,
                "unit": u,
                "total_quantity": 0.0,
                "listing_count": 0,
                "sellers": set(),
                "condition_breakdown": {},
                "colour_type_breakdown": {},
            }
        cu = b["cat_unit"][cu_key]
        cu["total_quantity"] = round(cu["total_quantity"] + qty, 3)
        cu["listing_count"] += 1
        cu["sellers"].add(raw_mat["artisan_id"])
        cu["condition_breakdown"][item.condition] = round(
            cu["condition_breakdown"].get(item.condition, 0.0) + qty, 3
        )
        cu["colour_type_breakdown"][ctype_label] = round(
            cu["colour_type_breakdown"].get(ctype_label, 0.0) + qty, 3
        )

    built: List[tuple[BuyerAreaGroupSummary, List[NearbyMaterialItem]]] = []
    for gkey, b in buckets.items():
        dists = b["distances"]
        min_dist = round(min(dists), 2) if dists else None
        cu_list = [
            BuyerCategoryUnitBreakdown(
                material_category=cu["material_category"],
                unit=cu["unit"],
                total_quantity=cu["total_quantity"],
                listing_count=cu["listing_count"],
                seller_count=len(cu["sellers"]),
                condition_breakdown=cu["condition_breakdown"],
                colour_type_breakdown=cu["colour_type_breakdown"],
            )
            for cu in b["cat_unit"].values()
        ]
        cu_list.sort(key=lambda c: c.total_quantity, reverse=True)

        summary = BuyerAreaGroupSummary(
            group_id=_encode_group_id(gkey),
            group_key=gkey,
            locality=b["locality"],
            pincode=b["pincode"],
            distance_km=min_dist,
            contributor_count=len(b["sellers"]),
            listing_count=len(b["items"]),
            totals_by_unit=b["totals_by_unit"],
            category_unit_breakdown=cu_list,
            condition_breakdown_by_unit=b["cond_by_unit"],
            colour_breakdown_by_unit=b["colour_by_unit"],
            is_saved=gkey in saved_keys,
            is_demo=any(bool(i.is_demo) for i in b["items"]),
        )
        built.append((summary, b["items"]))

    built.sort(
        key=lambda pair: (
            pair[0].distance_km if pair[0].distance_km is not None else 999999.0,
            -pair[0].listing_count,
        )
    )
    return built


@router.get("/groups", response_model=BuyerAreaGroupListResponse)
def list_buyer_area_groups(
    lat: Optional[float] = Query(default=None, ge=-90, le=90),
    lng: Optional[float] = Query(default=None, ge=-180, le=180),
    radius_km: Optional[float] = Query(default=None, gt=0, le=200),
    material_category: Optional[str] = Query(default=None),
    colour_type: Optional[str] = Query(default=None),
    colour: Optional[str] = Query(default=None),
    condition: Optional[str] = Query(default=None),
    unit: Optional[str] = Query(default=None),
    min_quantity: Optional[float] = Query(default=None, ge=0),
    max_quantity: Optional[float] = Query(default=None, ge=0),
    pincode: Optional[str] = Query(default=None),
    locality: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    buyer_id: str = Depends(get_current_artisan_id),
):
    """Area-wise material grouping and dashboard metrics for Bulk Buyers."""
    matched = _filter_buyer_materials(
        buyer_id=buyer_id,
        lat=lat,
        lng=lng,
        radius_km=radius_km,
        material_category=material_category,
        colour_type=colour_type,
        colour=colour,
        condition=condition,
        unit=unit,
        min_quantity=min_quantity,
        max_quantity=max_quantity,
        pincode=pincode,
        locality=locality,
        search=search,
    )
    saved_rows = _load_saved_groups(buyer_id)
    saved_keys = {str(r.get("group_key") or "") for r in saved_rows}
    built = _build_area_groups(matched, saved_keys)
    summaries = [g for g, _ in built]

    total_by_unit: Dict[str, float] = {}
    for _, item in matched:
        u = item.unit
        total_by_unit[u] = round(total_by_unit.get(u, 0.0) + item.available_quantity, 3)

    negotiations = _load_negotiations_for_user(buyer_id)
    active_neg_count = sum(
        1 for n in negotiations if n.get("status") in ("open", "countered")
    )

    from app.api.circular_exchange_coordination import _fetch_my_exchanges, _fetch_requests

    sent_reqs = _fetch_requests("requester_id", buyer_id)
    pending_reqs = sum(1 for r in sent_reqs if r.get("status") == "pending")
    my_exchanges = _fetch_my_exchanges(buyer_id)
    confirmed_exchanges = sum(
        1
        for ex in my_exchanges
        if ex.get("status") not in ("cancelled", "disputed")
    )
    cart_count = len(_load_cart_rows(buyer_id))

    dashboard = BuyerDashboardSummary(
        available_groups_count=len(summaries),
        nearby_areas_count=sum(1 for s in summaries if s.distance_km is not None)
        or len(summaries),
        total_available_by_unit=total_by_unit,
        active_negotiations_count=active_neg_count,
        pending_requests_count=pending_reqs,
        confirmed_exchanges_count=confirmed_exchanges,
        cart_items_count=cart_count,
    )
    return BuyerAreaGroupListResponse(
        dashboard=dashboard,
        groups=summaries,
        total=len(summaries),
    )


@router.get("/groups/{group_id}", response_model=BuyerAreaGroupDetailResponse)
def get_buyer_area_group_detail(
    group_id: str,
    material_category: Optional[str] = Query(default=None),
    colour_type: Optional[str] = Query(default=None),
    colour: Optional[str] = Query(default=None),
    condition: Optional[str] = Query(default=None),
    unit: Optional[str] = Query(default=None),
    buyer_id: str = Depends(get_current_artisan_id),
):
    """Return breakdown and individual seller listings for an area group."""
    target_key = _decode_group_id(group_id)
    matched = _filter_buyer_materials(
        buyer_id=buyer_id,
        material_category=material_category,
        colour_type=colour_type,
        colour=colour,
        condition=condition,
        unit=unit,
    )
    saved_keys = {str(r.get("group_key") or "") for r in _load_saved_groups(buyer_id)}
    built = _build_area_groups(matched, saved_keys)
    for summary, items in built:
        if summary.group_id == group_id or summary.group_key == target_key:
            return BuyerAreaGroupDetailResponse(
                group=summary,
                materials=items,
                total=len(items),
            )
    raise HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Area material group not found.",
    )


@router.get("/saved-groups", response_model=SavedGroupListResponse)
def list_saved_groups(buyer_id: str = Depends(get_current_artisan_id)):
    rows = _load_saved_groups(buyer_id)
    items = [
        SavedGroupResponse(
            id=str(r["id"]),
            group_key=str(r["group_key"]),
            locality=str(r["locality"]),
            pincode=r.get("pincode"),
            material_category=r.get("material_category"),
            created_at=str(r.get("created_at") or ""),
        )
        for r in rows
    ]
    return SavedGroupListResponse(saved_groups=items, total=len(items))


@router.post("/saved-groups", response_model=SavedGroupResponse, status_code=status.HTTP_201_CREATED)
def save_area_group(
    payload: SavedGroupCreatePayload,
    buyer_id: str = Depends(get_current_artisan_id),
):
    existing = _load_saved_groups(buyer_id)
    for r in existing:
        if r.get("group_key") == payload.group_key:
            return SavedGroupResponse(
                id=str(r["id"]),
                group_key=str(r["group_key"]),
                locality=str(r["locality"]),
                pincode=r.get("pincode"),
                material_category=r.get("material_category"),
                created_at=str(r.get("created_at") or ""),
            )

    rec = {
        "id": str(uuid.uuid4()),
        "buyer_id": buyer_id,
        "group_key": payload.group_key,
        "locality": payload.locality,
        "pincode": payload.pincode,
        "material_category": payload.material_category,
        "created_at": _now_iso(),
    }
    saved = _sb_insert(_T_SAVED, rec)
    if saved is None:
        with _LOCK:
            rows = _load_json(_SAVED_GROUPS_FILE)
            rows.append(rec)
            _save_json(_SAVED_GROUPS_FILE, rows)
        saved = rec
    return SavedGroupResponse(
        id=str(saved["id"]),
        group_key=str(saved["group_key"]),
        locality=str(saved["locality"]),
        pincode=saved.get("pincode"),
        material_category=saved.get("material_category"),
        created_at=str(saved.get("created_at") or ""),
    )


@router.delete("/saved-groups/{group_key}")
def remove_saved_group(
    group_key: str,
    buyer_id: str = Depends(get_current_artisan_id),
):
    if not _sb_delete(_T_SAVED, {"buyer_id": buyer_id, "group_key": group_key}):
        with _LOCK:
            rows = _load_json(_SAVED_GROUPS_FILE)
            rows = [
                r
                for r in rows
                if not (r.get("buyer_id") == buyer_id and r.get("group_key") == group_key)
            ]
            _save_json(_SAVED_GROUPS_FILE, rows)
    return {"success": True}


# ─── Feature 10: Multi-Seller Bulk Cart ──────────────────────────────────────


def _build_cart_response(buyer_id: str) -> BulkCartResponse:
    rows = _load_cart_rows(buyer_id)
    items: List[BulkCartItemResponse] = []
    groups_map: Dict[str, Dict[str, Any]] = {}
    totals_by_unit: Dict[str, float] = {}

    for row in rows:
        mat = _fetch_material_by_id(str(row["material_id"]))
        avail = float(mat["available_quantity"]) if mat else 0.0
        is_active = bool(mat and mat.get("status") in ("available", "partially_available") and avail > 0)
        req_qty = float(row["requested_quantity"])
        avail_changed = (not is_active) or (req_qty > avail)

        loc = (
            (mat.get("locality") or _extract_area(mat.get("location")))
            if mat
            else row.get("locality", "Location not specified")
        )
        pin = mat.get("pincode") if mat else row.get("pincode")
        area_key = f"{loc.lower()}|{pin or ''}"
        unit = mat["unit"] if mat else row["unit"]
        cat = mat["material_category"] if mat else row["material_category"]

        item_resp = BulkCartItemResponse(
            id=str(row["id"]),
            material_id=str(row["material_id"]),
            seller_id=str(row["seller_id"]),
            seller_name=_get_artisan_public_name(str(row["seller_id"])),
            material_category=cat,
            requested_quantity=req_qty,
            available_quantity=avail,
            unit=unit,
            condition=mat["condition"] if mat else row["condition"],
            colour_type=mat.get("colour_type") if mat else row.get("colour_type"),
            colours=list(mat.get("colours") or []) if mat else list(row.get("colours") or []),
            locality=loc,
            pincode=pin,
            area_key=area_key,
            image_url=mat.get("image_url") if mat else None,
            availability_changed=avail_changed,
            is_valid=is_active and req_qty <= avail,
            created_at=str(row.get("created_at") or ""),
            updated_at=str(row.get("updated_at") or ""),
        )
        items.append(item_resp)
        totals_by_unit[unit] = round(totals_by_unit.get(unit, 0.0) + req_qty, 3)

        gkey = f"{area_key}::{cat}::{unit}"
        if gkey not in groups_map:
            groups_map[gkey] = {
                "area_key": area_key,
                "locality": loc,
                "pincode": pin,
                "material_category": cat,
                "unit": unit,
                "combined_selected_quantity": 0.0,
                "sellers": set(),
                "items": [],
            }
        g = groups_map[gkey]
        g["combined_selected_quantity"] = round(g["combined_selected_quantity"] + req_qty, 3)
        g["sellers"].add(item_resp.seller_id)
        g["items"].append(item_resp)

    area_groups = [
        BulkCartAreaGroup(
            area_key=g["area_key"],
            locality=g["locality"],
            pincode=g["pincode"],
            material_category=g["material_category"],
            unit=g["unit"],
            combined_selected_quantity=g["combined_selected_quantity"],
            seller_count=len(g["sellers"]),
            items=g["items"],
        )
        for g in groups_map.values()
    ]
    return BulkCartResponse(
        items=items,
        groups=area_groups,
        totals_by_unit=totals_by_unit,
        total_items=len(items),
    )


@router.get("/cart", response_model=BulkCartResponse)
def get_bulk_cart(buyer_id: str = Depends(get_current_artisan_id)):
    return _build_cart_response(buyer_id)


@router.post("/cart/items", response_model=BulkCartResponse, status_code=status.HTTP_201_CREATED)
def add_to_bulk_cart(
    payload: BulkCartItemCreatePayload,
    buyer_id: str = Depends(get_current_artisan_id),
):
    mat = _fetch_material_by_id(payload.material_id)
    if not mat:
        raise HTTPException(status_code=404, detail="Material listing not found.")
    if mat["artisan_id"] == buyer_id:
        raise HTTPException(status_code=400, detail="Cannot add your own material to bulk cart.")

    avail = float(mat["available_quantity"])
    if mat["status"] not in ("available", "partially_available") or avail <= 0:
        raise HTTPException(status_code=409, detail="Material is no longer available.")
    if payload.requested_quantity > avail:
        raise HTTPException(
            status_code=422,
            detail=f"Requested quantity exceeds available stock ({avail} {mat['unit']}).",
        )

    existing = _load_cart_rows(buyer_id)
    if any(r.get("material_id") == payload.material_id for r in existing):
        raise HTTPException(
            status_code=409,
            detail="This material is already in your Bulk Cart. Adjust its quantity there.",
        )

    loc = (mat.get("locality") or _extract_area(mat.get("location"))).strip() or "Location not specified"
    pin = mat.get("pincode")
    now = _now_iso()
    rec = {
        "id": str(uuid.uuid4()),
        "buyer_id": buyer_id,
        "material_id": payload.material_id,
        "seller_id": mat["artisan_id"],
        "requested_quantity": float(payload.requested_quantity),
        "unit": mat["unit"],
        "area_key": f"{loc.lower()}|{pin or ''}",
        "locality": loc,
        "pincode": pin,
        "material_category": mat["material_category"],
        "condition": mat["condition"],
        "colour_type": mat.get("colour_type"),
        "colours": list(mat.get("colours") or []),
        "created_at": now,
        "updated_at": now,
    }
    saved = _sb_insert(_T_CART, rec)
    if saved is None:
        with _LOCK:
            rows = _load_json(_CART_ITEMS_FILE)
            rows.append(rec)
            _save_json(_CART_ITEMS_FILE, rows)
    return _build_cart_response(buyer_id)


@router.patch("/cart/items/{item_id}", response_model=BulkCartResponse)
def update_bulk_cart_item(
    item_id: str,
    payload: BulkCartItemUpdatePayload,
    buyer_id: str = Depends(get_current_artisan_id),
):
    rows = _load_cart_rows(buyer_id)
    target = next((r for r in rows if r.get("id") == item_id), None)
    if not target:
        raise HTTPException(status_code=404, detail="Cart item not found.")

    mat = _fetch_material_by_id(str(target["material_id"]))
    avail = float(mat["available_quantity"]) if mat else 0.0
    if not mat or payload.requested_quantity > avail:
        raise HTTPException(
            status_code=422,
            detail=f"Requested quantity exceeds available stock ({avail}).",
        )

    updates = {
        "requested_quantity": float(payload.requested_quantity),
        "updated_at": _now_iso(),
    }
    if _sb_update(_T_CART, item_id, updates) is None:
        with _LOCK:
            all_rows = _load_json(_CART_ITEMS_FILE)
            for r in all_rows:
                if r.get("id") == item_id and r.get("buyer_id") == buyer_id:
                    r.update(updates)
            _save_json(_CART_ITEMS_FILE, all_rows)
    return _build_cart_response(buyer_id)


@router.delete("/cart/items/{item_id}", response_model=BulkCartResponse)
def delete_bulk_cart_item(
    item_id: str,
    buyer_id: str = Depends(get_current_artisan_id),
):
    rows = _load_cart_rows(buyer_id)
    if not any(r.get("id") == item_id for r in rows):
        raise HTTPException(status_code=404, detail="Cart item not found.")

    if not _sb_delete(_T_CART, {"id": item_id, "buyer_id": buyer_id}):
        with _LOCK:
            all_rows = _load_json(_CART_ITEMS_FILE)
            all_rows = [
                r
                for r in all_rows
                if not (r.get("id") == item_id and r.get("buyer_id") == buyer_id)
            ]
            _save_json(_CART_ITEMS_FILE, all_rows)
    return _build_cart_response(buyer_id)


def _next_bulk_ref(existing_count: int) -> str:
    return f"BR-{existing_count + 1:03d}"


def _enrich_bulk_request(parent: Dict[str, Any]) -> BulkSourcingRequestResponse:
    parent_id = str(parent["id"])
    sb_items = _sb_select(_T_BULK_ITEMS, {"parent_request_id": parent_id})
    if sb_items is not None:
        raw_items = sb_items
    else:
        with _LOCK:
            raw_items = [
                r for r in _load_json(_BULK_ITEMS_FILE) if r.get("parent_request_id") == parent_id
            ]

    enriched_items: List[BulkRequestItemResponse] = []
    total_req = 0.0
    total_acc = 0.0
    pending_qty = 0.0
    rejected_qty = 0.0
    sellers = set()

    for it in raw_items:
        req_id = it.get("request_id")
        child_req = _get_request_by_id(str(req_id)) if req_id else None
        ex = _get_exchange_by_request_id(str(req_id)) if req_id else None

        neg_status = str(it.get("negotiation_status") or "pending")
        req_qty = float(it["requested_quantity"])
        acc_qty = float(it.get("accepted_quantity") or 0.0)

        if child_req:
            c_status = str(child_req.get("status") or "pending")
            if c_status == "accepted" and acc_qty <= 0:
                acc_qty = req_qty
                neg_status = "accepted"
            elif c_status == "rejected":
                neg_status = "rejected"
                acc_qty = 0.0
            elif c_status == "cancelled":
                neg_status = "cancelled"
                acc_qty = 0.0
        if ex and ex.get("status") == "completed":
            neg_status = "completed"
            if acc_qty <= 0:
                acc_qty = float(ex.get("agreed_quantity") or req_qty)

        total_req = round(total_req + req_qty, 3)
        if neg_status in ("accepted", "completed"):
            total_acc = round(total_acc + acc_qty, 3)
        elif neg_status in ("rejected", "cancelled", "withdrawn"):
            rejected_qty = round(rejected_qty + req_qty, 3)
        else:
            pending_qty = round(pending_qty + req_qty, 3)

        mat = _fetch_material_by_id(str(it["material_id"]))
        loc = (
            (mat.get("locality") or _extract_area(mat.get("location")))
            if mat
            else str(parent.get("locality") or "")
        )
        pin = mat.get("pincode") if mat else parent.get("pincode")
        sellers.add(str(it["seller_id"]))

        enriched_items.append(
            BulkRequestItemResponse(
                id=str(it["id"]),
                parent_request_id=parent_id,
                seller_id=str(it["seller_id"]),
                seller_name=_get_artisan_public_name(str(it["seller_id"])),
                material_id=str(it["material_id"]),
                material_category=mat["material_category"] if mat else str(parent["material_category"]),
                locality=loc,
                pincode=pin,
                request_id=str(req_id) if req_id else None,
                exchange_id=str(ex["id"]) if ex else it.get("exchange_id"),
                requested_quantity=req_qty,
                accepted_quantity=acc_qty,
                unit=str(it["unit"]),
                proposed_price=it.get("proposed_price"),
                counter_price=it.get("counter_price"),
                negotiation_status=neg_status,
                buyer_note=it.get("buyer_note"),
                seller_note=it.get("seller_note"),
                created_at=str(it.get("created_at") or ""),
                updated_at=str(it.get("updated_at") or ""),
            )
        )

    req_target = float(parent["required_quantity"])
    remaining = max(0.0, round(req_target - total_acc, 3))
    if total_acc >= req_target and req_target > 0:
        parent_status = "fulfilled"
    elif total_acc > 0:
        parent_status = "partially_fulfilled"
    elif any(i.negotiation_status == "countered" for i in enriched_items):
        parent_status = "negotiating"
    elif enriched_items and all(
        i.negotiation_status in ("rejected", "cancelled", "withdrawn")
        for i in enriched_items
    ):
        parent_status = "cancelled"
    else:
        parent_status = str(parent.get("status") or "open")

    return BulkSourcingRequestResponse(
        id=parent_id,
        reference_code=str(parent["reference_code"]),
        buyer_id=str(parent["buyer_id"]),
        material_category=str(parent["material_category"]),
        required_quantity=req_target,
        unit=str(parent["unit"]),
        area_key=parent.get("area_key"),
        locality=parent.get("locality"),
        pincode=parent.get("pincode"),
        matching_available_quantity=total_req,
        total_requested_quantity=total_req,
        total_accepted_quantity=total_acc,
        pending_quantity=pending_qty,
        rejected_quantity=rejected_qty,
        remaining_quantity=remaining,
        sellers_contacted_count=len(sellers),
        status=parent_status,
        items=enriched_items,
        created_at=str(parent.get("created_at") or ""),
        updated_at=str(parent.get("updated_at") or ""),
    )


@router.post("/cart/submit", response_model=BulkSourcingRequestListResponse, status_code=status.HTTP_201_CREATED)
def submit_bulk_cart(
    payload: BulkCartSubmitPayload = BulkCartSubmitPayload(),
    buyer_id: str = Depends(get_current_artisan_id),
):
    """Submit Bulk Cart into parent BulkSourcingRequest + independent per-seller child requests."""
    cart = _build_cart_response(buyer_id)
    if not cart.groups:
        raise HTTPException(status_code=400, detail="Bulk Cart is empty.")

    target_groups = cart.groups
    if payload.area_key or payload.material_category:
        target_groups = [
            g
            for g in cart.groups
            if (not payload.area_key or g.area_key == payload.area_key)
            and (
                not payload.material_category
                or g.material_category.lower() == payload.material_category.lower()
            )
        ]
    if not target_groups:
        raise HTTPException(status_code=404, detail="No matching cart group found to submit.")

    # Revalidate all items before creating any request
    for g in target_groups:
        for item in g.items:
            if not item.is_valid:
                raise HTTPException(
                    status_code=409,
                    detail=f"Availability changed for {item.material_category} ({item.seller_name}). Please adjust quantity before submitting.",
                )

    existing_parents = _sb_select(_T_BULK_REQ)
    base_count = len(existing_parents) if existing_parents is not None else len(_load_json(_BULK_REQUESTS_FILE))

    created_responses: List[BulkSourcingRequestResponse] = []
    submitted_item_ids: List[str] = []

    for idx, g in enumerate(target_groups):
        now = _now_iso()
        parent_id = str(uuid.uuid4())
        req_qty = payload.required_quantity if (payload.required_quantity and len(target_groups) == 1) else g.combined_selected_quantity
        parent_rec = {
            "id": parent_id,
            "reference_code": _next_bulk_ref(base_count + idx),
            "buyer_id": buyer_id,
            "material_category": g.material_category,
            "required_quantity": float(req_qty),
            "unit": g.unit,
            "area_key": g.area_key,
            "locality": g.locality,
            "pincode": g.pincode,
            "status": "open",
            "created_at": now,
            "updated_at": now,
        }
        saved_parent = _sb_insert(_T_BULK_REQ, parent_rec)
        if saved_parent is None:
            with _LOCK:
                rows = _load_json(_BULK_REQUESTS_FILE)
                rows.append(parent_rec)
                _save_json(_BULK_REQUESTS_FILE, rows)
            saved_parent = parent_rec

        for item in g.items:
            # Create independent standard circular_exchange_request so seller receives it normally
            child_req_rec = {
                "id": str(uuid.uuid4()),
                "material_id": item.material_id,
                "provider_id": item.seller_id,
                "requester_id": buyer_id,
                "requested_quantity": float(item.requested_quantity),
                "unit": item.unit,
                "message": payload.note or f"Bulk sourcing request {parent_rec['reference_code']}",
                "status": "pending",
                "created_at": now,
                "updated_at": now,
            }
            saved_child = _insert_request(child_req_rec)

            bulk_item_rec = {
                "id": str(uuid.uuid4()),
                "parent_request_id": parent_id,
                "seller_id": item.seller_id,
                "material_id": item.material_id,
                "request_id": saved_child["id"],
                "exchange_id": None,
                "requested_quantity": float(item.requested_quantity),
                "accepted_quantity": 0.0,
                "unit": item.unit,
                "proposed_price": None,
                "counter_price": None,
                "negotiation_status": "pending",
                "buyer_note": payload.note,
                "seller_note": None,
                "created_at": now,
                "updated_at": now,
            }
            if _sb_insert(_T_BULK_ITEMS, bulk_item_rec) is None:
                with _LOCK:
                    b_rows = _load_json(_BULK_ITEMS_FILE)
                    b_rows.append(bulk_item_rec)
                    _save_json(_BULK_ITEMS_FILE, b_rows)
            submitted_item_ids.append(item.id)

        created_responses.append(_enrich_bulk_request(saved_parent))

    # Remove submitted items from cart
    for cid in submitted_item_ids:
        if not _sb_delete(_T_CART, {"id": cid, "buyer_id": buyer_id}):
            with _LOCK:
                c_rows = _load_json(_CART_ITEMS_FILE)
                c_rows = [
                    r for r in c_rows if not (r.get("id") == cid and r.get("buyer_id") == buyer_id)
                ]
                _save_json(_CART_ITEMS_FILE, c_rows)

    return BulkSourcingRequestListResponse(
        requests=created_responses,
        total=len(created_responses),
    )


@router.get("/sourcing-requests/my", response_model=BulkSourcingRequestListResponse)
def list_my_bulk_requests(buyer_id: str = Depends(get_current_artisan_id)):
    sb = _sb_select(_T_BULK_REQ, {"buyer_id": buyer_id})
    if sb is not None:
        parents = sb
    else:
        with _LOCK:
            parents = [
                r for r in _load_json(_BULK_REQUESTS_FILE) if r.get("buyer_id") == buyer_id
            ]
    parents.sort(key=lambda r: r.get("created_at") or "", reverse=True)
    enriched = [_enrich_bulk_request(p) for p in parents]
    return BulkSourcingRequestListResponse(requests=enriched, total=len(enriched))


@router.get("/bulk-requests/{request_id}", response_model=BulkSourcingRequestResponse)
def get_bulk_request_detail(
    request_id: str,
    buyer_id: str = Depends(get_current_artisan_id),
):
    sb = _sb_select(_T_BULK_REQ, {"id": request_id})
    if sb is not None:
        parent = sb[0] if sb else None
    else:
        with _LOCK:
            parent = next(
                (r for r in _load_json(_BULK_REQUESTS_FILE) if r.get("id") == request_id),
                None,
            )
    if not parent:
        raise HTTPException(status_code=404, detail="Bulk sourcing request not found.")
    if parent.get("buyer_id") != buyer_id:
        raise HTTPException(status_code=403, detail="Not authorized to view this bulk request.")
    return _enrich_bulk_request(parent)


# ─── Feature 09: Buyer-Seller Negotiations ───────────────────────────────────


def _enrich_negotiation(row: Dict[str, Any], current_user_id: str) -> NegotiationResponse:
    mat = _fetch_material_by_id(str(row["material_id"]))
    loc = (
        (mat.get("locality") or _extract_area(mat.get("location")))
        if mat
        else "Location not specified"
    )
    pin = mat.get("pincode") if mat else None
    general_loc = f"{loc} – {pin}" if pin else loc
    ex = _get_exchange_by_request_id(str(row["request_id"])) if row.get("request_id") else None
    msgs = [
        NegotiationMessage(**m) for m in (row.get("messages") or []) if isinstance(m, dict)
    ]
    return NegotiationResponse(
        id=str(row["id"]),
        buyer_id=str(row["buyer_id"]),
        seller_id=str(row["seller_id"]),
        seller_name=_get_artisan_public_name(str(row["seller_id"])),
        buyer_name=_get_artisan_public_name(str(row["buyer_id"])),
        material_id=str(row["material_id"]),
        material_category=mat["material_category"] if mat else "Material",
        available_quantity=float(mat["available_quantity"]) if mat else 0.0,
        unit=mat["unit"] if mat else "kg",
        condition=mat["condition"] if mat else "Clean",
        colour_type=mat.get("colour_type") if mat else None,
        colours=list(mat.get("colours") or []) if mat else [],
        image_url=mat.get("image_url") if mat else None,
        general_location=general_loc,
        bulk_request_item_id=row.get("bulk_request_item_id"),
        request_id=row.get("request_id"),
        exchange_id=str(ex["id"]) if ex else None,
        requested_quantity=float(row["requested_quantity"]),
        proposed_price=row.get("proposed_price"),
        counter_quantity=row.get("counter_quantity"),
        counter_price=row.get("counter_price"),
        status=str(row.get("status") or "open"),
        is_buyer=(str(row["buyer_id"]) == current_user_id),
        is_demo=bool(row.get("is_demo")),
        messages=msgs,
        created_at=str(row.get("created_at") or ""),
        updated_at=str(row.get("updated_at") or ""),
    )


@router.get("/negotiations", response_model=NegotiationListResponse)
def list_negotiations(user_id: str = Depends(get_current_artisan_id)):
    rows = _load_negotiations_for_user(user_id)
    enriched = [_enrich_negotiation(r, user_id) for r in rows]
    return NegotiationListResponse(negotiations=enriched, total=len(enriched))


@router.post("/negotiations", response_model=NegotiationResponse, status_code=status.HTTP_201_CREATED)
def create_negotiation(
    payload: NegotiationCreatePayload,
    buyer_id: str = Depends(get_current_artisan_id),
):
    mat = _fetch_material_by_id(payload.material_id)
    if not mat:
        raise HTTPException(status_code=404, detail="Material listing not found.")
    if mat["artisan_id"] == buyer_id:
        raise HTTPException(status_code=400, detail="Cannot negotiate on your own material.")
    avail = float(mat["available_quantity"])
    if avail <= 0:
        raise HTTPException(status_code=409, detail="Material is unavailable.")
    if payload.requested_quantity > avail:
        raise HTTPException(
            status_code=422,
            detail=f"Requested quantity exceeds available stock ({avail} {mat['unit']}).",
        )

    now = _now_iso()
    initial_msg = {
        "sender_role": "buyer",
        "text": payload.message or f"Enquiry for {payload.requested_quantity} {mat['unit']}",
        "quantity": float(payload.requested_quantity),
        "price": payload.proposed_price,
        "timestamp": now,
    }
    rec = {
        "id": str(uuid.uuid4()),
        "buyer_id": buyer_id,
        "seller_id": mat["artisan_id"],
        "material_id": payload.material_id,
        "bulk_request_item_id": payload.bulk_request_item_id,
        "request_id": None,
        "requested_quantity": float(payload.requested_quantity),
        "proposed_price": payload.proposed_price,
        "counter_quantity": None,
        "counter_price": None,
        "status": "open",
        "messages": [initial_msg],
        "created_at": now,
        "updated_at": now,
    }
    saved = _sb_insert(_T_NEGOTIATIONS, rec)
    if saved is None:
        with _LOCK:
            rows = _load_json(_NEGOTIATIONS_FILE)
            rows.append(rec)
            _save_json(_NEGOTIATIONS_FILE, rows)
        saved = rec
    return _enrich_negotiation(saved, buyer_id)


@router.patch("/negotiations/{negotiation_id}", response_model=NegotiationResponse)
def update_negotiation(
    negotiation_id: str,
    payload: NegotiationActionPayload,
    user_id: str = Depends(get_current_artisan_id),
):
    rows = _load_negotiations_for_user(user_id)
    neg = next((r for r in rows if r.get("id") == negotiation_id), None)
    if not neg:
        raise HTTPException(status_code=404, detail="Negotiation not found.")

    is_buyer = neg["buyer_id"] == user_id
    is_seller = neg["seller_id"] == user_id
    if not (is_buyer or is_seller):
        raise HTTPException(status_code=403, detail="Not authorized.")

    if neg["status"] in ("accepted", "rejected", "withdrawn"):
        raise HTTPException(
            status_code=409,
            detail=f"Negotiation is already {neg['status']}.",
        )

    now = _now_iso()
    messages = list(neg.get("messages") or [])
    updates: Dict[str, Any] = {"updated_at": now}

    if payload.action == "withdraw":
        if not is_buyer:
            raise HTTPException(status_code=403, detail="Only buyer can withdraw.")
        updates["status"] = "withdrawn"
        messages.append({
            "sender_role": "buyer",
            "text": payload.message or "Request withdrawn by buyer.",
            "timestamp": now,
        })
    elif payload.action == "reject":
        updates["status"] = "rejected"
        messages.append({
            "sender_role": "buyer" if is_buyer else "seller",
            "text": payload.message or "Offer rejected.",
            "timestamp": now,
        })
    elif payload.action == "propose":
        if not is_buyer:
            raise HTTPException(status_code=403, detail="Only buyer can send a buyer proposal.")
        if payload.quantity is not None:
            updates["requested_quantity"] = float(payload.quantity)
        if payload.price is not None:
            updates["proposed_price"] = payload.price
        updates["status"] = "open"
        messages.append({
            "sender_role": "buyer",
            "text": payload.message or "Updated offer sent.",
            "quantity": payload.quantity or neg["requested_quantity"],
            "price": payload.price if payload.price is not None else neg.get("proposed_price"),
            "timestamp": now,
        })
    elif payload.action == "counteroffer":
        if not is_seller:
            raise HTTPException(status_code=403, detail="Only seller can send a counteroffer.")
        if payload.quantity is not None:
            updates["counter_quantity"] = float(payload.quantity)
        if payload.price is not None:
            updates["counter_price"] = payload.price
        updates["status"] = "countered"
        messages.append({
            "sender_role": "seller",
            "text": payload.message or "Counteroffer sent by seller.",
            "quantity": payload.quantity,
            "price": payload.price,
            "timestamp": now,
        })
    elif payload.action == "accept":
        # Agreed quantity is counter_quantity if seller countered, else requested_quantity
        agreed_qty = float(
            neg.get("counter_quantity") or neg["requested_quantity"]
        )
        mat = _fetch_material_by_id(str(neg["material_id"]))
        if not mat or float(mat["available_quantity"]) < agreed_qty:
            raise HTTPException(
                status_code=409,
                detail="Insufficient available quantity to confirm this exchange.",
            )
        req_id = neg.get("request_id")
        if not req_id:
            req_rec = {
                "id": str(uuid.uuid4()),
                "material_id": str(neg["material_id"]),
                "provider_id": str(neg["seller_id"]),
                "requester_id": str(neg["buyer_id"]),
                "requested_quantity": agreed_qty,
                "unit": mat["unit"],
                "message": "Confirmed via Bulk Buyer Negotiation",
                "status": "pending",
                "created_at": now,
                "updated_at": now,
            }
            saved_req = _insert_request(req_rec)
            req_id = saved_req["id"]
        else:
            _update_request(str(req_id), {"requested_quantity": agreed_qty, "updated_at": now})

        # Confirm via existing atomic exchange acceptance (called with seller_id)
        accept_exchange_request(str(req_id), artisan_id=str(neg["seller_id"]))
        updates["request_id"] = req_id
        updates["status"] = "accepted"
        messages.append({
            "sender_role": "buyer" if is_buyer else "seller",
            "text": payload.message or f"Accepted {agreed_qty} {mat['unit']} — exchange confirmed.",
            "quantity": agreed_qty,
            "price": neg.get("counter_price") or neg.get("proposed_price"),
            "timestamp": now,
        })

    updates["messages"] = messages
    saved = _sb_update(_T_NEGOTIATIONS, negotiation_id, updates)
    if saved is None:
        with _LOCK:
            all_rows = _load_json(_NEGOTIATIONS_FILE)
            for r in all_rows:
                if r.get("id") == negotiation_id:
                    r.update(updates)
                    saved = dict(r)
                    break
            _save_json(_NEGOTIATIONS_FILE, all_rows)
    return _enrich_negotiation(saved or {**neg, **updates}, user_id)
