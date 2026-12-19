"""Idempotent Mumbai Demo Data Seeder for HastKala Circular Exchange.

Seeds 32 realistic textile waste listings across 10 Mumbai / MMR localities,
8 demo artisan accounts, 1 demo bulk buyer account, and lifecycle-valid
requests, negotiations, and completed/cancelled exchanges.

Never overwrites or deletes real user data.
"""

from __future__ import annotations

import json
import os
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

DEMO_NAMESPACE = uuid.UUID("8f6e4a2b-9c3d-4e5f-a1b2-7c8d9e0f1a2b")

DEMO_ARTISANS: Dict[str, Dict[str, str]] = {
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-01")): {
        "name": "Artisan Demo 01 – Dharavi",
        "locality": "Dharavi",
        "pincode": "400017",
    },
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-02")): {
        "name": "Artisan Demo 02 – Andheri East",
        "locality": "Andheri East",
        "pincode": "400069",
    },
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-03")): {
        "name": "Artisan Demo 03 – Saki Naka",
        "locality": "Saki Naka",
        "pincode": "400072",
    },
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-04")): {
        "name": "Artisan Demo 04 – Kurla",
        "locality": "Kurla",
        "pincode": "400070",
    },
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-05")): {
        "name": "Artisan Demo 05 – Bandra East",
        "locality": "Bandra East",
        "pincode": "400051",
    },
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-06")): {
        "name": "Artisan Demo 06 – Goregaon East",
        "locality": "Goregaon East",
        "pincode": "400063",
    },
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-07")): {
        "name": "Artisan Demo 07 – Bhiwandi",
        "locality": "Bhiwandi",
        "pincode": "421302",
    },
    str(uuid.uuid5(DEMO_NAMESPACE, "artisan-08")): {
        "name": "Artisan Demo 08 – Thane",
        "locality": "Thane",
        "pincode": "400601",
    },
}

DEMO_BUYER_ID = str(uuid.uuid5(DEMO_NAMESPACE, "buyer-01"))
DEMO_BUYER_NAME = "Buyer Demo – Mumbai Textile Co."

DEMO_ARTISAN_IDS = list(DEMO_ARTISANS.keys())


def is_demo_artisan_id(user_id: Optional[str]) -> bool:
    if not user_id:
        return False
    return user_id in DEMO_ARTISANS or user_id == DEMO_BUYER_ID


def get_demo_account_name(user_id: Optional[str]) -> Optional[str]:
    if not user_id:
        return None
    if user_id in DEMO_ARTISANS:
        return DEMO_ARTISANS[user_id]["name"]
    if user_id == DEMO_BUYER_ID:
        return DEMO_BUYER_NAME
    return None


def _demo_uuid(key: str) -> str:
    return str(uuid.uuid5(DEMO_NAMESPACE, key))


# 32 realistic material listings across 10 Mumbai / MMR localities
# Tuple: (key, artisan_idx, category, qty, avail, unit, cond, loc, pin, city, ctype, colours, dom, bg, desc)
_SEED_MATERIALS_SPEC: List[tuple] = [
    # Dharavi – 400017 (3 listings)
    ("mat-01", 0, "Cotton Fabric", 45.0, 45.0, "kg", "Clean", "Dharavi", "400017", "Mumbai", "Pure White", ["Pure White"], "Pure White", None, "Leftover pure white cotton offcuts from garment stitching."),
    ("mat-02", 0, "Denim", 30.0, 30.0, "kg", "Slightly Dirty", "Dharavi", "400017", "Mumbai", "Single Colour", ["Blue"], "Blue", None, "Indigo denim cut pieces suitable for upcycling bags."),
    ("mat-03", 1, "Mixed Textile", 25.0, 25.0, "kg", "Mixed", "Dharavi", "400017", "Mumbai", "Multiple Colours / Mixed", ["Red", "Blue", "Yellow"], "Red", None, "Assorted colourful cotton-blend trims."),
    # Andheri East – 400069 (4 listings)
    ("mat-04", 1, "Cotton Fabric", 60.0, 60.0, "kg", "Clean", "Andheri East", "400069", "Mumbai", "Single Colour", ["White"], "White", None, "Clean white cambric cotton remnants from shirt cutting."),
    ("mat-05", 1, "Silk Fabric", 15.0, 15.0, "kg", "Clean", "Andheri East", "400069", "Mumbai", "Single Colour", ["Red"], "Red", None, "Crimson festive silk saree border scraps."),
    ("mat-06", 2, "Cotton Fabric", 40.0, 40.0, "kg", "Clean", "Andheri East", "400069", "Mumbai", "Pure White", ["Pure White"], "Pure White", None, "Pure white combed cotton roll ends."),
    ("mat-07", 0, "Denim", 35.0, 35.0, "metres", "Clean", "Andheri East", "400069", "Mumbai", "Single Colour", ["Black"], "Black", None, "Black stretch denim end-of-bolt rolls."),
    # Saki Naka – 400072 (3 listings)
    ("mat-08", 2, "Denim", 75.0, 75.0, "kg", "Clean", "Saki Naka", "400072", "Mumbai", "Single Colour", ["Blue"], "Blue", None, "Heavyweight blue denim offcuts from jeans unit."),
    ("mat-09", 2, "Synthetic Fabric", 40.0, 40.0, "kg", "Mixed", "Saki Naka", "400072", "Mumbai", "Multiple Colours / Mixed", ["Green", "Blue", "Pink"], "Green", None, "Polyester-georgette mixed colour panels."),
    ("mat-10", 3, "Cotton Fabric", 30.0, 30.0, "kg", "Clean", "Saki Naka", "400072", "Mumbai", "Printed / Patterned", ["White", "Blue", "Red"], "White", "White", "Block-printed cotton kurti cutaways."),
    # Kurla – 400070 (3 listings)
    ("mat-11", 3, "Cotton Fabric", 35.0, 35.0, "kg", "Slightly Dirty", "Kurla", "400070", "Mumbai", "Single Colour", ["Beige"], "Beige", None, "Beige cotton twill workshop cuttings."),
    ("mat-12", 3, "Yarn / Thread", 18.0, 18.0, "kg", "Clean", "Kurla", "400070", "Mumbai", "Multiple Colours / Mixed", ["Red", "Yellow", "Green"], "Red", None, "Cones of leftover embroidery thread."),
    ("mat-13", 4, "Wool", 12.0, 12.0, "kg", "Clean", "Kurla", "400070", "Mumbai", "Single Colour", ["Brown"], "Brown", None, "Warm woollen blend winterwear trimmings."),
    # Bandra East – 400051 (3 listings)
    ("mat-14", 4, "Yarn / Thread", 20.0, 20.0, "kg", "Clean", "Bandra East", "400051", "Mumbai", "Single Colour", ["Black"], "Black", None, "Black mercerised cotton yarn cones."),
    ("mat-15", 4, "Silk Fabric", 22.0, 22.0, "metres", "Clean", "Bandra East", "400051", "Mumbai", "Printed / Patterned", ["Pink", "Orange", "Yellow"], "Pink", "Pink", "Handloom silk floral patterned pieces."),
    ("mat-16", 0, "Cotton Fabric", 28.0, 28.0, "kg", "Clean", "Bandra East", "400051", "Mumbai", "Pure White", ["Pure White"], "Pure White", None, "Crisp pure white poplin scraps."),
    # Goregaon East – 400063 (3 listings)
    ("mat-17", 5, "Mixed Textile", 50.0, 50.0, "kg", "Mixed", "Goregaon East", "400063", "Mumbai", "Multiple Colours / Mixed", ["Orange", "Purple", "Blue"], "Orange", None, "Mixed festival costume fabric offcuts."),
    ("mat-18", 5, "Cotton Fabric", 80.0, 80.0, "pieces", "Clean", "Goregaon East", "400063", "Mumbai", "Single Colour", ["Yellow"], "Yellow", None, "Pre-cut yellow cotton square swatches."),
    ("mat-19", 1, "Synthetic Fabric", 25.0, 25.0, "kg", "Slightly Dirty", "Goregaon East", "400063", "Mumbai", "Single Colour", ["Grey"], "Grey", None, "Grey satin lining leftovers."),
    # Malad West – 400064 (3 listings)
    ("mat-20", 5, "Cotton Fabric", 55.0, 55.0, "kg", "Clean", "Malad West", "400064", "Mumbai", "Natural / Unbleached", [], None, None, "Unbleached raw kora cotton fabric."),
    ("mat-21", 2, "Yarn / Thread", 500.0, 500.0, "grams", "Clean", "Malad West", "400064", "Mumbai", "Single Colour", ["Purple"], "Purple", None, "Purple zari and silk embroidery thread."),
    ("mat-22", 4, "Mixed Textile", 32.0, 32.0, "kg", "Damaged", "Malad West", "400064", "Mumbai", "Multiple Colours / Mixed", ["Brown", "Grey"], "Brown", None, "Shredded textile waste suitable for stuffing/recycling."),
    # Bhandup – 400078 (3 listings)
    ("mat-23", 3, "Denim", 45.0, 45.0, "kg", "Slightly Dirty", "Bhandup", "400078", "Mumbai", "Single Colour", ["Blue"], "Blue", None, "Washed blue denim leg cuttings."),
    ("mat-24", 5, "Cotton Fabric", 40.0, 40.0, "metres", "Clean", "Bhandup", "400078", "Mumbai", "Single Colour", ["Green"], "Green", None, "Olive green canvas cotton bolts."),
    ("mat-25", 0, "Synthetic Fabric", 30.0, 30.0, "kg", "Clean", "Bhandup", "400078", "Mumbai", "Single Colour", ["Black"], "Black", None, "Black polyester jersey offcuts."),
    # Bhiwandi – 421302 (4 listings — separate from Mumbai)
    ("mat-26", 6, "Cotton Fabric", 150.0, 150.0, "kg", "Clean", "Bhiwandi", "421302", "Bhiwandi", "Single Colour", ["White"], "White", None, "Powerloom white cotton chindi bulk lot."),
    ("mat-27", 6, "Mixed Textile", 90.0, 90.0, "kg", "Mixed", "Bhiwandi", "421302", "Bhiwandi", "Multiple Colours / Mixed", ["Red", "Blue", "Green", "Yellow"], "Red", None, "Bulk mill-end mixed textile assortment."),
    ("mat-28", 6, "Cotton Fabric", 120.0, 100.0, "kg", "Clean", "Bhiwandi", "421302", "Bhiwandi", "Pure White", ["Pure White"], "Pure White", None, "Bleached pure white mill cotton waste."),
    ("mat-29", 6, "Denim", 85.0, 85.0, "kg", "Clean", "Bhiwandi", "421302", "Bhiwandi", "Single Colour", ["Blue"], "Blue", None, "Bulk indigo denim mill-end rolls."),
    # Thane – 400601 (3 listings — separate from Mumbai)
    ("mat-30", 7, "Synthetic Fabric", 65.0, 65.0, "kg", "Clean", "Thane", "400601", "Thane", "Single Colour", ["Grey"], "Grey", None, "Clean grey polyester-cotton suiting offcuts."),
    ("mat-31", 7, "Cotton Fabric", 48.0, 48.0, "kg", "Clean", "Thane", "400601", "Thane", "Printed / Patterned", ["Beige", "Brown", "Orange"], "Beige", "Beige", "Printed upholstery cotton remnants."),
    ("mat-32", 7, "Wool", 20.0, 20.0, "kg", "Slightly Dirty", "Thane", "400601", "Thane", "Single Colour", ["Brown"], "Brown", None, "Woollen felt and blanket edge trims."),
]


def build_demo_materials() -> List[Dict[str, Any]]:
    now = datetime.now(timezone.utc)
    items: List[Dict[str, Any]] = []
    for idx, spec in enumerate(_SEED_MATERIALS_SPEC):
        (
            key,
            artisan_idx,
            cat,
            qty,
            avail,
            unit,
            cond,
            loc,
            pin,
            city,
            ctype,
            colours,
            dom,
            bg,
            desc,
        ) = spec
        ts = (now - timedelta(hours=idx * 3 + 2)).isoformat()
        items.append(
            {
                "id": _demo_uuid(key),
                "artisan_id": DEMO_ARTISAN_IDS[artisan_idx],
                "material_category": cat,
                "quantity": qty,
                "original_quantity": qty,
                "unit": unit,
                "condition": cond,
                "location": f"{loc}, {city}",
                "latitude": None,
                "longitude": None,
                "pincode": pin,
                "locality": loc,
                "sub_locality": None,
                "city": city,
                "state": "Maharashtra",
                "colour_type": ctype,
                "colours": colours,
                "dominant_colour": dom,
                "background_colour": bg,
                "description": desc,
                "image_url": None,
                "image_urls": [],
                "available_quantity": avail,
                "reserved_quantity": 0.0,
                "status": "partially_available" if avail < qty else "available",
                "is_demo": True,
                "created_at": ts,
                "updated_at": ts,
            }
        )
    return items


def build_demo_requests_and_exchanges() -> tuple[List[Dict[str, Any]], List[Dict[str, Any]], List[Dict[str, Any]]]:
    now = datetime.now(timezone.utc)
    t1 = (now - timedelta(days=3)).isoformat()
    t2 = (now - timedelta(days=2)).isoformat()
    t3 = (now - timedelta(days=1)).isoformat()

    mat_bhiwandi_pw = _demo_uuid("mat-28")  # Artisan 07 (idx 6) -> 20 kg completed
    mat_dharavi_cot = _demo_uuid("mat-01")  # Artisan 01 (idx 0) -> pending request
    mat_andheri_cot = _demo_uuid("mat-04")  # Artisan 02 (idx 1) -> accepted exchange
    mat_kurla_cot = _demo_uuid("mat-11")    # Artisan 04 (idx 3) -> cancelled request

    req_completed_id = _demo_uuid("req-completed-01")
    req_pending_id = _demo_uuid("req-pending-01")
    req_accepted_id = _demo_uuid("req-accepted-01")
    req_cancelled_id = _demo_uuid("req-cancelled-01")

    requests = [
        {
            "id": req_completed_id,
            "material_id": mat_bhiwandi_pw,
            "provider_id": DEMO_ARTISAN_IDS[6],
            "requester_id": DEMO_BUYER_ID,
            "requested_quantity": 20.0,
            "unit": "kg",
            "message": "Demo: Bulk sourcing pure white cotton chindi.",
            "status": "accepted",
            "is_demo": True,
            "created_at": t1,
            "updated_at": t2,
        },
        {
            "id": req_pending_id,
            "material_id": mat_dharavi_cot,
            "provider_id": DEMO_ARTISAN_IDS[0],
            "requester_id": DEMO_BUYER_ID,
            "requested_quantity": 15.0,
            "unit": "kg",
            "message": "Demo: Interested in clean white cotton offcuts.",
            "status": "pending",
            "is_demo": True,
            "created_at": t3,
            "updated_at": t3,
        },
        {
            "id": req_accepted_id,
            "material_id": mat_andheri_cot,
            "provider_id": DEMO_ARTISAN_IDS[1],
            "requester_id": DEMO_ARTISAN_IDS[0],
            "requested_quantity": 10.0,
            "unit": "kg",
            "message": "Demo: Needed for patchwork cushion line.",
            "status": "accepted",
            "is_demo": True,
            "created_at": t2,
            "updated_at": t3,
        },
        {
            "id": req_cancelled_id,
            "material_id": mat_kurla_cot,
            "provider_id": DEMO_ARTISAN_IDS[3],
            "requester_id": DEMO_BUYER_ID,
            "requested_quantity": 12.0,
            "unit": "kg",
            "message": "Demo: Cancelled sourcing request.",
            "status": "cancelled",
            "is_demo": True,
            "created_at": t1,
            "updated_at": t2,
        },
    ]

    exchanges = [
        {
            "id": _demo_uuid("ex-completed-01"),
            "request_id": req_completed_id,
            "material_id": mat_bhiwandi_pw,
            "material_category": "Cotton Fabric",
            "general_location": "Bhiwandi – 421302",
            "provider_id": DEMO_ARTISAN_IDS[6],
            "requester_id": DEMO_BUYER_ID,
            "agreed_quantity": 20.0,
            "unit": "kg",
            "status": "completed",
            "handover_note": "Demo: Handed over at Bhiwandi loom unit.",
            "provider_confirmed": True,
            "requester_confirmed": True,
            "provider_confirmed_handover": True,
            "requester_confirmed_receipt": True,
            "provider_confirmed_at": t2,
            "requester_confirmed_at": t2,
            "completed_at": t2,
            "inventory_deducted": True,
            "timeline": [
                {"status": "request_accepted", "label": "Request Accepted", "actor_role": "provider", "timestamp": t1},
                {"status": "handed_over", "label": "Material Handed Over", "actor_role": "provider", "timestamp": t2},
                {"status": "completed", "label": "Completed", "actor_role": "requester", "timestamp": t2},
            ],
            "is_demo": True,
            "created_at": t1,
            "updated_at": t2,
        },
        {
            "id": _demo_uuid("ex-accepted-01"),
            "request_id": req_accepted_id,
            "material_id": mat_andheri_cot,
            "material_category": "Cotton Fabric",
            "general_location": "Andheri East – 400069",
            "provider_id": DEMO_ARTISAN_IDS[1],
            "requester_id": DEMO_ARTISAN_IDS[0],
            "agreed_quantity": 10.0,
            "unit": "kg",
            "status": "handover_planned",
            "handover_note": "Demo: Pickup scheduled for tomorrow morning.",
            "provider_confirmed": False,
            "requester_confirmed": False,
            "provider_confirmed_handover": False,
            "requester_confirmed_receipt": False,
            "inventory_deducted": False,
            "timeline": [
                {"status": "request_accepted", "label": "Request Accepted", "actor_role": "provider", "timestamp": t2},
                {"status": "handover_planned", "label": "Handover Planned", "actor_role": "requester", "timestamp": t3},
            ],
            "is_demo": True,
            "created_at": t2,
            "updated_at": t3,
        },
    ]

    negotiations = [
        {
            "id": _demo_uuid("neg-01"),
            "buyer_id": DEMO_BUYER_ID,
            "seller_id": DEMO_ARTISAN_IDS[2],
            "material_id": _demo_uuid("mat-08"),
            "bulk_request_item_id": None,
            "request_id": None,
            "requested_quantity": 50.0,
            "proposed_price": 1500.0,
            "counter_quantity": 45.0,
            "counter_price": 1450.0,
            "status": "countered",
            "messages": [
                {"sender_role": "buyer", "text": "Demo: Interested in 50 kg blue denim offcuts.", "quantity": 50.0, "price": 1500.0, "timestamp": t2},
                {"sender_role": "seller", "text": "Demo: Can supply 45 kg clean sorted denim at ₹1450.", "quantity": 45.0, "price": 1450.0, "timestamp": t3},
            ],
            "is_demo": True,
            "created_at": t2,
            "updated_at": t3,
        }
    ]

    return requests, exchanges, negotiations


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
        json.dump(items, f, indent=2, ensure_ascii=False)


def _is_demo_row(row: Dict[str, Any]) -> bool:
    if row.get("is_demo") is True:
        return True
    aid = str(row.get("artisan_id") or row.get("provider_id") or row.get("buyer_id") or "")
    return is_demo_artisan_id(aid)


def seed_mumbai_demo_data(data_dir: Optional[Path] = None) -> Dict[str, int]:
    """Idempotently seed Mumbai demo records into the active store without touching real data."""
    base_dir = data_dir or (Path(__file__).resolve().parent.parent.parent / "data")
    mat_file = base_dir / "circular_exchange_materials.json"
    req_file = base_dir / "circular_exchange_requests.json"
    ex_file = base_dir / "circular_exchange_exchanges.json"
    neg_file = base_dir / "circular_exchange_negotiations.json"

    demo_mats = build_demo_materials()
    demo_reqs, demo_exs, demo_negs = build_demo_requests_and_exchanges()

    def _upsert_by_id(path: Path, new_rows: List[Dict[str, Any]]) -> int:
        existing = _load_json(path)
        real_only = [r for r in existing if not _is_demo_row(r)]
        merged = list(real_only) + list(new_rows)
        _save_json(path, merged)
        return len(new_rows)

    m_count = _upsert_by_id(mat_file, demo_mats)
    r_count = _upsert_by_id(req_file, demo_reqs)
    e_count = _upsert_by_id(ex_file, demo_exs)
    n_count = _upsert_by_id(neg_file, demo_negs)

    return {
        "materials": m_count,
        "requests": r_count,
        "exchanges": e_count,
        "negotiations": n_count,
        "artisans": len(DEMO_ARTISANS),
        "buyers": 1,
    }


def reset_mumbai_demo_data(data_dir: Optional[Path] = None) -> Dict[str, int]:
    """Remove only demo records; real user data remains untouched."""
    base_dir = data_dir or (Path(__file__).resolve().parent.parent.parent / "data")
    files = {
        "materials": base_dir / "circular_exchange_materials.json",
        "requests": base_dir / "circular_exchange_requests.json",
        "exchanges": base_dir / "circular_exchange_exchanges.json",
        "negotiations": base_dir / "circular_exchange_negotiations.json",
    }
    removed: Dict[str, int] = {}
    for key, path in files.items():
        existing = _load_json(path)
        kept = [r for r in existing if not _is_demo_row(r)]
        removed[key] = len(existing) - len(kept)
        if path.exists():
            _save_json(path, kept)
    return removed


def get_demo_status(data_dir: Optional[Path] = None) -> Dict[str, Any]:
    base_dir = data_dir or (Path(__file__).resolve().parent.parent.parent / "data")
    mats = _load_json(base_dir / "circular_exchange_materials.json")
    demo_mats = [r for r in mats if _is_demo_row(r)]
    real_mats = [r for r in mats if not _is_demo_row(r)]
    return {
        "demo_materials": len(demo_mats),
        "real_materials": len(real_mats),
        "demo_artisans": len(DEMO_ARTISANS),
        "demo_buyers": 1,
    }
