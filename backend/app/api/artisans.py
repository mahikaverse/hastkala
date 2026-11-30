import logging
import uuid
from typing import Any, Dict, Optional

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.storage import save_upload
from app.models import Artisan, User
from app.core.security import get_current_user

logger = logging.getLogger("rackai.api.artisans")

router = APIRouter(prefix="/api/artisans", tags=["Artisans"])


def _artisan_dict(a: Artisan) -> Dict[str, Any]:
    return {
        "id": a.id,
        "user_id": a.user_id or "",
        "name": a.name or "",
        "avatar_url": a.avatar_url or "",
        "bio": a.bio or "",
        "craft_specialization": a.craft_specialization or "",
        "location": a.location or "",
        "state": a.state or "",
        "years_of_experience": a.years_of_experience or 0,
        "craft_story": a.craft_story or "",
        "contact_email": a.contact_email,
        "contact_phone": a.contact_phone,
        "website": a.website,
        "instagram": a.instagram,
        "facebook": a.facebook,
        "is_verified": bool(a.is_verified),
        "created_at": a.created_at.isoformat() if a.created_at else None,
        "followers_count": a.followers_count or 0,
        "products_count": a.products_count or 0,
        "average_rating": float(a.average_rating or 0),
        "total_reviews": a.total_reviews or 0,
    }


class ProfileIn(BaseModel):
    id: Optional[str] = None
    user_id: Optional[str] = None
    name: str = ""
    avatar_url: str = ""
    bio: str = ""
    craft_specialization: str = ""
    location: str = ""
    state: str = ""
    years_of_experience: int = 0
    craft_story: str = ""
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    website: Optional[str] = None
    instagram: Optional[str] = None
    facebook: Optional[str] = None


class StoryIn(BaseModel):
    craft_story: str = ""


@router.get("/profile")
def get_profile(
    user_id: str,
    db: Session = Depends(get_db),
):
    row = db.scalar(select(Artisan).where(Artisan.user_id == user_id))
    if row is None:
        return {"success": True, "data": None}
    return {"success": True, "data": _artisan_dict(row)}


@router.post("/profile")
def upsert_profile(payload: ProfileIn, db: Session = Depends(get_db)):
    user_id = payload.user_id or ""
    if not user_id:
        raise HTTPException(status_code=400, detail="user_id is required")

    row = None
    if payload.id and not payload.id.startswith("ap_"):
        row = db.get(Artisan, payload.id)
    if row is None:
        row = db.scalar(select(Artisan).where(Artisan.user_id == user_id))

    if row is None:
        row = Artisan(id=str(uuid.uuid4()), user_id=user_id)
        db.add(row)

    row.user_id = user_id
    row.name = payload.name
    row.avatar_url = payload.avatar_url
    row.bio = payload.bio
    row.craft_specialization = payload.craft_specialization
    row.location = payload.location
    row.state = payload.state
    row.years_of_experience = payload.years_of_experience
    row.craft_story = payload.craft_story
    row.contact_email = payload.contact_email
    row.contact_phone = payload.contact_phone
    row.website = payload.website
    row.instagram = payload.instagram
    row.facebook = payload.facebook
    db.commit()
    db.refresh(row)
    return {"success": True, "data": _artisan_dict(row)}


@router.put("/profile/story")
def save_story(payload: StoryIn, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    row = db.scalar(select(Artisan).where(Artisan.user_id == user.id))
    if row is None:
        row = Artisan(id=str(uuid.uuid4()), user_id=user.id, name=user.name)
        db.add(row)
    row.craft_story = payload.craft_story
    db.commit()
    return {"success": True}


@router.post("/profile/avatar")
async def upload_avatar(
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    data = await file.read()
    if not data:
        raise HTTPException(status_code=400, detail="Empty file")
    try:
        # Validates MIME/ext/size + magic bytes; UUID filename under uploads/artisans/
        url = save_upload(
            data,
            filename=file.filename or "avatar.jpg",
            subfolder="artisans",
            content_type=file.content_type,
        )
    except ValueError as ve:
        raise HTTPException(status_code=400, detail=str(ve))

    row = db.scalar(select(Artisan).where(Artisan.user_id == user.id))
    if row is None:
        row = Artisan(id=str(uuid.uuid4()), user_id=user.id, name=user.name)
        db.add(row)
    row.avatar_url = url
    db.commit()
    return {"success": True, "url": url}


@router.post("/profile/photo")
async def upload_profile_photo(
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Generic profile photo upload (uploads/profiles/)."""
    data = await file.read()
    if not data:
        raise HTTPException(status_code=400, detail="Empty file")
    try:
        url = save_upload(
            data,
            filename=file.filename or "profile.jpg",
            subfolder="profiles",
            content_type=file.content_type,
        )
    except ValueError as ve:
        raise HTTPException(status_code=400, detail=str(ve))
    return {"success": True, "url": url}
