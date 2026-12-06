"""Persistence for Product Studio projects, images, jobs, and version history."""

from __future__ import annotations

import json
import logging
import os
import threading
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

from PIL import Image

from app.core.config import settings
from app.core.supabase import get_supabase
from app.product_studio.schemas import StudioProject

logger = logging.getLogger("hastkala.product_studio.storage")

BACKEND_DIR = Path(__file__).resolve().parents[2]
DATA_DIR = BACKEND_DIR / "data"
STUDIO_DB_FILE = DATA_DIR / "product_studio_projects.json"
STUDIO_JOBS_FILE = DATA_DIR / "product_studio_jobs.json"
STUDIO_UPLOADS_DIR = DATA_DIR / "uploads" / "product_studio"

DATA_DIR.mkdir(parents=True, exist_ok=True)
STUDIO_UPLOADS_DIR.mkdir(parents=True, exist_ok=True)

_LOCK = threading.Lock()


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _atomic_write_json(path: Path, payload: Any) -> None:
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    os.replace(tmp, path)


def _read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return default


def save_studio_image_file(
    project_id: str,
    image_id: str,
    kind: str,  # "original", "thumb", "generated", "history_<id>"
    img: Image.Image,
    fmt: str = "JPEG",
    quality: int = 92,
) -> str:
    """Save image to local uploads/product_studio/ (and Supabase Storage if configured), returning URL path."""
    proj_dir = STUDIO_UPLOADS_DIR / project_id
    proj_dir.mkdir(parents=True, exist_ok=True)
    ext = "png" if fmt.upper() == "PNG" else "jpg"
    filename = f"{image_id}_{kind}.{ext}"
    file_path = proj_dir / filename

    if fmt.upper() == "PNG":
        img.save(file_path, format="PNG")
    else:
        img.convert("RGB").save(file_path, format="JPEG", quality=quality)

    rel_url = f"/uploads/product_studio/{project_id}/{filename}"

    # Best-effort upload to Supabase Storage when configured
    if settings.SUPABASE_URL and settings.SUPABASE_SECRET_KEY:
        try:
            sb = get_supabase()
            bucket = "product-studio"
            storage_path = f"{project_id}/{filename}"
            sb.storage.from_(bucket).upload(
                storage_path,
                file_path.read_bytes(),
                {"content-type": f"image/{ext}", "upsert": "true"},
            )
        except Exception as e:
            logger.debug(f"[STORAGE] Supabase upload skipped/failed: {e}")

    return rel_url


def resolve_local_image_path(url_or_path: str) -> Path:
    """Resolve a /uploads/product_studio/... URL back to its local disk path."""
    cleaned = (url_or_path or "").split("?")[0]
    if "/uploads/product_studio/" in cleaned:
        suffix = cleaned.split("/uploads/product_studio/", 1)[1]
        return STUDIO_UPLOADS_DIR / suffix
    return Path(cleaned)


def make_thumbnail(img: Image.Image, max_dim: int = 420) -> Image.Image:
    thumb = img.convert("RGB")
    thumb.thumbnail((max_dim, max_dim), Image.LANCZOS)
    return thumb


def save_project(project: StudioProject) -> StudioProject:
    project.updated_at = utc_now_iso()
    with _LOCK:
        all_projects: Dict[str, Any] = _read_json(STUDIO_DB_FILE, {})
        all_projects[project.id] = project.model_dump(mode="json")
        _atomic_write_json(STUDIO_DB_FILE, all_projects)

    # Best-effort Supabase Postgres mirror
    if settings.SUPABASE_URL and settings.SUPABASE_SECRET_KEY:
        try:
            sb = get_supabase()
            sb.table("product_studio_projects").upsert({
                "id": project.id,
                "user_id": project.user_id,
                "product_id": project.product_id,
                "marketplace": project.marketplace.value,
                "category": project.category,
                "status": project.status,
                "updated_at": project.updated_at,
            }).execute()
        except Exception as e:
            logger.debug(f"[DB] Supabase project sync skipped: {e}")

    return project


def get_project(project_id: str, user_id: Optional[str] = None) -> Optional[StudioProject]:
    with _LOCK:
        all_projects: Dict[str, Any] = _read_json(STUDIO_DB_FILE, {})
        raw = all_projects.get(project_id)
    if not raw:
        return None
    proj = StudioProject.model_validate(raw)
    if user_id and proj.user_id not in ("anonymous", user_id):
        raise PermissionError("You do not have access to this Product Studio project.")
    return proj


def list_projects(user_id: Optional[str] = None) -> List[StudioProject]:
    with _LOCK:
        all_projects: Dict[str, Any] = _read_json(STUDIO_DB_FILE, {})
    items = [StudioProject.model_validate(v) for v in all_projects.values()]
    if user_id:
        items = [p for p in items if p.user_id in ("anonymous", user_id)]
    items.sort(key=lambda p: p.updated_at, reverse=True)
    return items


def create_job(project_id: str, image_id: Optional[str], job_type: str) -> Dict[str, Any]:
    job = {
        "id": f"job_{uuid.uuid4().hex[:12]}",
        "project_id": project_id,
        "image_id": image_id,
        "job_type": job_type,
        "status": "queued",
        "progress": 0,
        "total": 0,
        "completed": 0,
        "error_message": None,
        "created_at": utc_now_iso(),
        "updated_at": utc_now_iso(),
    }
    with _LOCK:
        jobs = _read_json(STUDIO_JOBS_FILE, {})
        jobs[job["id"]] = job
        _atomic_write_json(STUDIO_JOBS_FILE, jobs)
    return job


def update_job(job_id: str, **updates: Any) -> Optional[Dict[str, Any]]:
    with _LOCK:
        jobs = _read_json(STUDIO_JOBS_FILE, {})
        job = jobs.get(job_id)
        if not job:
            return None
        job.update(updates)
        job["updated_at"] = utc_now_iso()
        jobs[job_id] = job
        _atomic_write_json(STUDIO_JOBS_FILE, jobs)
    return job


def get_job(job_id: str) -> Optional[Dict[str, Any]]:
    with _LOCK:
        jobs = _read_json(STUDIO_JOBS_FILE, {})
        return jobs.get(job_id)
