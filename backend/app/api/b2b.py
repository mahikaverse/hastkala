import logging
import uuid
from datetime import datetime
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.ai.b2b_matcher import match_requirement_with_groq
from app.core.database import get_db
from app.models import (
    Artisan,
    B2BEnquiry,
    B2BOrder,
    B2BQuote,
    B2BRequirement,
    B2BSavedArtisan,
    Product,
    User,
)
from app.schemas.b2b import B2BMatchResponse, B2BRequirementMatchRequest

logger = logging.getLogger("rackai.api.b2b")

router = APIRouter(prefix="/api/b2b", tags=["B2B"])


def _row_to_dict(row, table_cols: Optional[List[str]] = None) -> Dict[str, Any]:
    data = {}
    for col in row.__table__.columns:
        val = getattr(row, col.name)
        if isinstance(val, datetime):
            data[col.name] = val.isoformat()
        else:
            data[col.name] = float(val) if hasattr(val, "as_integer_ratio") and col.name in (
                "price", "budget_min", "budget_max", "budget", "price_per_piece",
                "total_amount", "average_rating",
            ) else val
    return data


def _parse_dt(val: Any) -> Optional[datetime]:
    if val is None or val == "":
        return None
    if isinstance(val, datetime):
        return val
    try:
        s = str(val).replace("Z", "+00:00")
        return datetime.fromisoformat(s)
    except ValueError:
        for fmt in ("%d/%m/%Y", "%Y-%m-%d"):
            try:
                return datetime.strptime(str(val), fmt)
            except ValueError:
                continue
    return None


# ==================== REQUIREMENTS CRUD ====================

class RequirementIn(BaseModel):
    id: Optional[str] = None
    buyer_id: Optional[str] = None
    title: str = ""
    description: Optional[str] = ""
    category: Optional[str] = ""
    material: Optional[str] = None
    craft_type: Optional[str] = None
    quantity: Optional[int] = 0
    budget_min: Optional[float] = None
    budget_max: Optional[float] = None
    delivery_location: Optional[str] = None
    deadline: Optional[str] = None
    customization: Optional[str] = None
    status: Optional[str] = "active"


@router.get("/requirements")
def list_requirements(
    buyer_id: Optional[str] = None,
    status: Optional[str] = None,
    db: Session = Depends(get_db),
):
    q = select(B2BRequirement)
    if buyer_id:
        q = q.where(B2BRequirement.buyer_id == buyer_id)
    if status:
        q = q.where(B2BRequirement.status == status)
    rows = db.scalars(q.order_by(B2BRequirement.created_at.desc())).all()
    return {"success": True, "data": [_row_to_dict(r) for r in rows]}


@router.post("/requirements", status_code=201)
def create_requirement(payload: RequirementIn, db: Session = Depends(get_db)):
    row = B2BRequirement(
        id=payload.id or str(uuid.uuid4()),
        buyer_id=payload.buyer_id or None,
        title=payload.title,
        description=payload.description or "",
        category=payload.category or "",
        material=payload.material,
        craft_type=payload.craft_type,
        quantity=payload.quantity or 0,
        budget_min=payload.budget_min,
        budget_max=payload.budget_max,
        delivery_location=payload.delivery_location,
        deadline=_parse_dt(payload.deadline),
        customization=payload.customization,
        status=payload.status or "active",
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


@router.put("/requirements/{req_id}")
def update_requirement(req_id: str, payload: RequirementIn, db: Session = Depends(get_db)):
    row = db.get(B2BRequirement, req_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Requirement not found")
    for field in (
        "buyer_id", "title", "description", "category", "material", "craft_type",
        "quantity", "budget_min", "budget_max", "delivery_location", "customization", "status",
    ):
        if hasattr(payload, field) and getattr(payload, field) is not None:
            setattr(row, field, getattr(payload, field))
    if payload.deadline is not None:
        row.deadline = _parse_dt(payload.deadline)
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


@router.delete("/requirements/{req_id}")
def delete_requirement(req_id: str, db: Session = Depends(get_db)):
    row = db.get(B2BRequirement, req_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Requirement not found")
    db.delete(row)
    db.commit()
    return {"success": True}


# ==================== ENQUIRIES CRUD ====================

class EnquiryIn(BaseModel):
    id: Optional[str] = None
    buyer_id: Optional[str] = None
    buyer_name: Optional[str] = ""
    artisan_id: Optional[str] = None
    product_id: Optional[str] = None
    requirement_id: Optional[str] = None
    message: Optional[str] = ""
    quantity: Optional[int] = 0
    budget: Optional[float] = None
    delivery_location: Optional[str] = None
    deadline: Optional[str] = None
    customization: Optional[str] = None
    status: Optional[str] = "pending"


@router.get("/enquiries")
def list_enquiries(
    buyer_id: Optional[str] = None,
    artisan_id: Optional[str] = None,
    product_id: Optional[str] = None,
    requirement_id: Optional[str] = None,
    db: Session = Depends(get_db),
):
    q = select(B2BEnquiry)
    if buyer_id:
        q = q.where(B2BEnquiry.buyer_id == buyer_id)
    if artisan_id:
        q = q.where(B2BEnquiry.artisan_id == artisan_id)
    if product_id:
        q = q.where(B2BEnquiry.product_id == product_id)
    if requirement_id:
        q = q.where(B2BEnquiry.requirement_id == requirement_id)
    rows = db.scalars(q.order_by(B2BEnquiry.created_at.desc())).all()
    return {"success": True, "data": [_row_to_dict(r) for r in rows]}


@router.post("/enquiries", status_code=201)
def create_enquiry(payload: EnquiryIn, db: Session = Depends(get_db)):
    row = B2BEnquiry(
        id=payload.id or str(uuid.uuid4()),
        buyer_id=payload.buyer_id or None,
        buyer_name=payload.buyer_name or "",
        artisan_id=payload.artisan_id or None,
        product_id=payload.product_id or None,
        requirement_id=payload.requirement_id or None,
        message=payload.message or "",
        quantity=payload.quantity or 0,
        budget=payload.budget,
        delivery_location=payload.delivery_location,
        deadline=_parse_dt(payload.deadline),
        customization=payload.customization,
        status=payload.status or "pending",
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


@router.put("/enquiries/{eid}")
def update_enquiry(eid: str, payload: EnquiryIn, db: Session = Depends(get_db)):
    row = db.get(B2BEnquiry, eid)
    if row is None:
        raise HTTPException(status_code=404, detail="Enquiry not found")
    for field in (
        "buyer_id", "buyer_name", "artisan_id", "product_id", "requirement_id",
        "message", "quantity", "budget", "delivery_location", "customization", "status",
    ):
        if hasattr(payload, field) and getattr(payload, field) is not None:
            setattr(row, field, getattr(payload, field))
    if payload.deadline is not None:
        row.deadline = _parse_dt(payload.deadline)
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


@router.delete("/enquiries/{eid}")
def delete_enquiry(eid: str, db: Session = Depends(get_db)):
    row = db.get(B2BEnquiry, eid)
    if row is None:
        raise HTTPException(status_code=404, detail="Enquiry not found")
    db.delete(row)
    db.commit()
    return {"success": True}


# ==================== QUOTES CRUD ====================

class QuoteIn(BaseModel):
    id: Optional[str] = None
    enquiry_id: Optional[str] = None
    artisan_id: Optional[str] = None
    quantity: Optional[int] = 0
    price_per_piece: Optional[float] = 0
    lead_time_days: Optional[int] = 0
    message: Optional[str] = ""
    status: Optional[str] = "pending"


@router.get("/quotes")
def list_quotes(
    enquiry_id: Optional[str] = None,
    artisan_id: Optional[str] = None,
    db: Session = Depends(get_db),
):
    q = select(B2BQuote)
    if enquiry_id:
        q = q.where(B2BQuote.enquiry_id == enquiry_id)
    if artisan_id:
        q = q.where(B2BQuote.artisan_id == artisan_id)
    rows = db.scalars(q.order_by(B2BQuote.created_at.desc())).all()
    return {"success": True, "data": [_row_to_dict(r) for r in rows]}


@router.post("/quotes", status_code=201)
def create_quote(payload: QuoteIn, db: Session = Depends(get_db)):
    row = B2BQuote(
        id=payload.id or str(uuid.uuid4()),
        enquiry_id=payload.enquiry_id or None,
        artisan_id=payload.artisan_id or None,
        quantity=payload.quantity or 0,
        price_per_piece=payload.price_per_piece or 0,
        lead_time_days=payload.lead_time_days or 0,
        message=payload.message or "",
        status=payload.status or "pending",
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


@router.put("/quotes/{qid}")
def update_quote(qid: str, payload: QuoteIn, db: Session = Depends(get_db)):
    row = db.get(B2BQuote, qid)
    if row is None:
        raise HTTPException(status_code=404, detail="Quote not found")
    for field in ("enquiry_id", "artisan_id", "quantity", "price_per_piece", "lead_time_days", "message", "status"):
        if hasattr(payload, field) and getattr(payload, field) is not None:
            setattr(row, field, getattr(payload, field))
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


# ==================== ORDERS CRUD ====================

class OrderIn(BaseModel):
    id: Optional[str] = None
    buyer_id: Optional[str] = None
    artisan_id: Optional[str] = None
    product_id: Optional[str] = None
    quote_id: Optional[str] = None
    enquiry_id: Optional[str] = None
    product_name: Optional[str] = ""
    quantity: Optional[int] = 0
    price_per_piece: Optional[float] = 0
    total_amount: Optional[float] = 0
    lead_time_days: Optional[int] = 0
    delivery_location: Optional[str] = None
    status: Optional[str] = "enquiry"
    artisan_message: Optional[str] = None


@router.get("/orders")
def list_orders(
    buyer_id: Optional[str] = None,
    artisan_id: Optional[str] = None,
    db: Session = Depends(get_db),
):
    q = select(B2BOrder)
    if buyer_id:
        q = q.where(B2BOrder.buyer_id == buyer_id)
    if artisan_id:
        q = q.where(B2BOrder.artisan_id == artisan_id)
    rows = db.scalars(q.order_by(B2BOrder.created_at.desc())).all()
    return {"success": True, "data": [_row_to_dict(r) for r in rows]}


@router.post("/orders", status_code=201)
def create_order(payload: OrderIn, db: Session = Depends(get_db)):
    row = B2BOrder(
        id=payload.id or str(uuid.uuid4()),
        buyer_id=payload.buyer_id or None,
        artisan_id=payload.artisan_id or None,
        product_id=payload.product_id or None,
        quote_id=payload.quote_id or None,
        enquiry_id=payload.enquiry_id or None,
        product_name=payload.product_name or "",
        quantity=payload.quantity or 0,
        price_per_piece=payload.price_per_piece or 0,
        total_amount=payload.total_amount or 0,
        lead_time_days=payload.lead_time_days or 0,
        delivery_location=payload.delivery_location,
        status=payload.status or "enquiry",
        artisan_message=payload.artisan_message,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


@router.put("/orders/{oid}")
def update_order(oid: str, payload: OrderIn, db: Session = Depends(get_db)):
    row = db.get(B2BOrder, oid)
    if row is None:
        raise HTTPException(status_code=404, detail="Order not found")
    for field in (
        "buyer_id", "artisan_id", "product_id", "quote_id", "enquiry_id",
        "product_name", "quantity", "price_per_piece", "total_amount",
        "lead_time_days", "delivery_location", "status", "artisan_message",
    ):
        if hasattr(payload, field) and getattr(payload, field) is not None:
            setattr(row, field, getattr(payload, field))
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


# ==================== SAVED ARTISANS ====================

@router.get("/saved-artisans")
def list_saved_artisans(buyer_id: str, db: Session = Depends(get_db)):
    rows = db.scalars(
        select(B2BSavedArtisan)
        .where(B2BSavedArtisan.buyer_id == buyer_id)
        .order_by(B2BSavedArtisan.created_at.desc())
    ).all()
    out = []
    for r in rows:
        d = _row_to_dict(r)
        artisan = db.get(Artisan, r.artisan_id) if r.artisan_id else None
        d["artisans"] = _row_to_dict(artisan) if artisan else None
        out.append(d)
    return {"success": True, "data": out}


class SavedArtisanIn(BaseModel):
    buyer_id: str
    artisan_id: str


@router.post("/saved-artisans", status_code=201)
def save_artisan(payload: SavedArtisanIn, db: Session = Depends(get_db)):
    existing = db.scalar(
        select(B2BSavedArtisan).where(
            B2BSavedArtisan.buyer_id == payload.buyer_id,
            B2BSavedArtisan.artisan_id == payload.artisan_id,
        )
    )
    if existing:
        return _row_to_dict(existing)
    row = B2BSavedArtisan(
        id=str(uuid.uuid4()),
        buyer_id=payload.buyer_id,
        artisan_id=payload.artisan_id,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _row_to_dict(row)


@router.delete("/saved-artisans")
def unsave_artisan(
    buyer_id: str = Query(...),
    artisan_id: str = Query(...),
    db: Session = Depends(get_db),
):
    db.execute(
        delete(B2BSavedArtisan).where(
            B2BSavedArtisan.buyer_id == buyer_id,
            B2BSavedArtisan.artisan_id == artisan_id,
        )
    )
    db.commit()
    return {"success": True}


@router.get("/saved-artisans/check")
def is_saved(
    buyer_id: str = Query(...),
    artisan_id: str = Query(...),
    db: Session = Depends(get_db),
):
    row = db.scalar(
        select(B2BSavedArtisan).where(
            B2BSavedArtisan.buyer_id == buyer_id,
            B2BSavedArtisan.artisan_id == artisan_id,
        )
    )
    return {"saved": row is not None}


# ==================== ARTISANS READ (for matching/explore) ====================

@router.get("/artisans")
def list_artisans(
    craft: Optional[str] = None,
    location: Optional[str] = None,
    state: Optional[str] = None,
    limit: int = 50,
    db: Session = Depends(get_db),
):
    q = select(Artisan)
    if craft:
        q = q.where(Artisan.craft_specialization.ilike(f"%{craft}%"))
    if location:
        q = q.where(Artisan.location.ilike(f"%{location}%"))
    if state:
        q = q.where(Artisan.state == state)
    rows = db.scalars(q.order_by(Artisan.created_at.desc()).limit(limit)).all()
    return {"success": True, "data": [_row_to_dict(r) for r in rows]}


@router.get("/artisans/{artisan_id}")
def get_artisan(artisan_id: str, db: Session = Depends(get_db)):
    row = db.get(Artisan, artisan_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Artisan not found")
    return {"success": True, "data": _row_to_dict(row)}


# ==================== AI MATCH (existing behaviour) ====================

@router.post("/match-artisans", response_model=B2BMatchResponse)
async def match_artisans_endpoint(req: B2BRequirementMatchRequest):
    """Analyze a B2B requirement using Groq AI and match with best-suited artisans."""
    logger.info(
        f"B2B match request: title='{req.title}', qty={req.quantity}, deadline='{req.deadline}', "
        f"loc='{req.delivery_location}'"
    )
    try:
        response = match_requirement_with_groq(req)
        return response
    except Exception as e:
        logger.error(f"Error matching artisans with Groq: {e}", exc_info=True)
        return B2BMatchResponse(
            success=False,
            requirement_summary=f"Requirement for {req.title}",
            ai_analysis="Could not complete AI analysis at this moment.",
            matches=[],
            total_matches=0,
            error=str(e),
        )


@router.get("/match-requirement/{requirement_id}", response_model=B2BMatchResponse)
async def match_existing_requirement(requirement_id: str, db: Session = Depends(get_db)):
    """Fetch an existing posted requirement by ID from PostgreSQL and run Groq AI matching."""
    try:
        r = db.get(B2BRequirement, requirement_id)
        if r is None:
            raise HTTPException(status_code=404, detail="Requirement not found")
        req = B2BRequirementMatchRequest(
            requirement_id=requirement_id,
            title=r.title or "Handicraft Requirement",
            category=r.category or None,
            craft_type=r.craft_type,
            material=r.material,
            quantity=r.quantity,
            budget_min=float(r.budget_min) if r.budget_min is not None else None,
            budget_max=float(r.budget_max) if r.budget_max is not None else None,
            delivery_location=r.delivery_location,
            deadline=str(r.deadline) if r.deadline else None,
            customization=r.customization,
            description=r.description,
        )
        return match_requirement_with_groq(req)
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error matching existing requirement {requirement_id}: {e}", exc_info=True)
        raise HTTPException(status_code=500, detail=str(e))
