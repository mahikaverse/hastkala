"""Persistence for Image Workflow projects, slots, templates, and edit history."""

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
from app.product_image_workflow.schemas import WorkflowProject, WorkflowTemplate

logger = logging.getLogger("hastkala.image_workflow.storage")

BACKEND_DIR = Path(__file__).resolve().parents[2]
DATA_DIR = BACKEND_DIR / "data"
WF_PROJECTS_FILE = DATA_DIR / "image_workflow_projects.json"
WF_TEMPLATES_FILE = DATA_DIR / "image_workflow_templates.json"
WF_UPLOADS_DIR = DATA_DIR / "uploads" / "image_workflow"

DATA_DIR.mkdir(parents=True, exist_ok=True)
WF_UPLOADS_DIR.mkdir(parents=True, exist_ok=True)

_LOCK = threading.Lock()


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


def _atomic_write(path: Path, data: Any) -> None:
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2), encoding="utf-8")
    os.replace(tmp, path)


def _read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return default


def save_workflow_image(
    project_id: str,
    slot_id: str,
    kind: str,
    img: Image.Image,
    fmt: str = "JPEG",
    quality: int = 93,
) -> str:
    proj_dir = WF_UPLOADS_DIR / project_id
    proj_dir.mkdir(parents=True, exist_ok=True)
    ext = "png" if fmt.upper() == "PNG" else "jpg"
    filename = f"{slot_id}_{kind}.{ext}"
    path = proj_dir / filename
    if fmt.upper() == "PNG":
        img.save(path, format="PNG")
    else:
        img.convert("RGB").save(path, format="JPEG", quality=quality)

    if settings.SUPABASE_URL and settings.SUPABASE_SECRET_KEY:
        try:
            sb = get_supabase()
            storage_key = f"workflow/{project_id}/{filename}"
            sb.storage.from_("product-studio").upload(
                storage_key,
                path.read_bytes(),
                {"content-type": f"image/{ext}", "upsert": "true"},
            )
            public_url = sb.storage.from_("product-studio").get_public_url(storage_key)
            if public_url:
                sep = "&" if "?" in str(public_url) else "?"
                return f"{str(public_url).rstrip('?')}{sep}v={uuid.uuid4().hex[:8]}"
        except Exception as e:
            logger.debug(f"[WF STORAGE] Supabase skipped: {e}")

    return f"/uploads/image_workflow/{project_id}/{filename}"


def resolve_workflow_image_path(url: str) -> Path:
    cleaned = (url or "").split("?")[0]
    if "/uploads/image_workflow/" in cleaned:
        return WF_UPLOADS_DIR / cleaned.split("/uploads/image_workflow/", 1)[1]
    if "/workflow/" in cleaned:
        rel = cleaned.split("/workflow/", 1)[1]
        local_candidate = WF_UPLOADS_DIR / rel
        if local_candidate.exists():
            return local_candidate
    return Path(cleaned)


def download_image_if_remote(url: str) -> Path:
    """Resolve local path, or download remote http(s) URL into local cache."""
    local_path = resolve_workflow_image_path(url)
    if local_path.exists():
        return local_path
    cleaned = (url or "").strip()
    if cleaned.startswith("http://") or cleaned.startswith("https://"):
        import urllib.request
        cache_name = f"cache_{uuid.uuid5(uuid.NAMESPACE_URL, cleaned.split('?')[0]).hex}.jpg"
        cache_path = WF_UPLOADS_DIR / cache_name
        if not cache_path.exists():
            urllib.request.urlretrieve(cleaned, str(cache_path))
        return cache_path
    return local_path


def save_project(project: WorkflowProject) -> WorkflowProject:
    project.updated_at = utc_now()
    with _LOCK:
        all_p: Dict[str, Any] = _read_json(WF_PROJECTS_FILE, {})
        all_p[project.id] = project.model_dump(mode="json")
        _atomic_write(WF_PROJECTS_FILE, all_p)
    return project


def get_project(project_id: str, user_id: Optional[str] = None) -> Optional[WorkflowProject]:
    with _LOCK:
        all_p: Dict[str, Any] = _read_json(WF_PROJECTS_FILE, {})
        raw = all_p.get(project_id)
    if not raw:
        return None
    proj = WorkflowProject.model_validate(raw)
    if user_id and proj.user_id not in ("anonymous", user_id):
        raise PermissionError("Access denied for this image workflow project.")
    return proj


def list_projects(user_id: Optional[str] = None) -> List[WorkflowProject]:
    with _LOCK:
        all_p: Dict[str, Any] = _read_json(WF_PROJECTS_FILE, {})
    items = [WorkflowProject.model_validate(v) for v in all_p.values()]
    if user_id:
        items = [p for p in items if p.user_id in ("anonymous", user_id)]
    items.sort(key=lambda p: p.updated_at, reverse=True)
    return items


def save_template(tpl: WorkflowTemplate) -> WorkflowTemplate:
    with _LOCK:
        all_t: Dict[str, Any] = _read_json(WF_TEMPLATES_FILE, {})
        all_t[tpl.id] = tpl.model_dump(mode="json")
        _atomic_write(WF_TEMPLATES_FILE, all_t)
    return tpl


def list_templates(user_id: Optional[str] = None) -> List[WorkflowTemplate]:
    with _LOCK:
        all_t: Dict[str, Any] = _read_json(WF_TEMPLATES_FILE, {})
    items = [WorkflowTemplate.model_validate(v) for v in all_t.values()]
    if user_id:
        items = [t for t in items if t.is_system or t.user_id in ("anonymous", "system", user_id)]
    items.sort(key=lambda t: t.created_at, reverse=True)
    return items


def get_template(template_id: str) -> Optional[WorkflowTemplate]:
    with _LOCK:
        all_t: Dict[str, Any] = _read_json(WF_TEMPLATES_FILE, {})
        raw = all_t.get(template_id)
    return WorkflowTemplate.model_validate(raw) if raw else None


def new_id(prefix: str) -> str:
    return f"{prefix}_{uuid.uuid4().hex[:10]}"
