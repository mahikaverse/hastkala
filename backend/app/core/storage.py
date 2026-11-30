import logging
import re
import uuid
from pathlib import Path
from typing import Optional, Tuple

from app.core.config import settings

logger = logging.getLogger("rackai.storage")

# backend/uploads/ — created automatically on import / startup
BACKEND_ROOT = Path(__file__).resolve().parents[2]
UPLOADS_DIR = BACKEND_ROOT / "uploads"

ALLOWED_SUBFOLDERS = ("products", "artisans", "profiles", "temp")
ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".gif"}
ALLOWED_MIME_PREFIXES = ("image/",)
MAX_UPLOAD_BYTES = 5 * 1024 * 1024  # 5 MB


def ensure_upload_dirs() -> None:
    """Create the required uploads/ directory tree."""
    UPLOADS_DIR.mkdir(parents=True, exist_ok=True)
    for sub in ALLOWED_SUBFOLDERS:
        (UPLOADS_DIR / sub).mkdir(parents=True, exist_ok=True)


ensure_upload_dirs()


def _detect_ext(data: bytes) -> Optional[str]:
    if data[:3] == b"\xff\xd8\xff":
        return ".jpg"
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return ".png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return ".webp"
    if data[:6] in (b"GIF87a", b"GIF89a"):
        return ".gif"
    return None


def validate_image_upload(
    data: bytes,
    filename: str = "",
    content_type: Optional[str] = None,
) -> Tuple[bool, str, str]:
    """
    Validate extension, MIME type, size and magic bytes.
    Returns (ok, error_message, safe_extension_with_dot).
    """
    if not data:
        return False, "Empty file", ""
    if len(data) > MAX_UPLOAD_BYTES:
        return False, "File too large (max 5 MB)", ""

    # Extension check (from original filename, if present)
    ext_from_name = ""
    if filename and "." in filename:
        ext_from_name = "." + filename.rsplit(".", 1)[-1].lower()
        if ext_from_name not in ALLOWED_EXTENSIONS:
            return False, "File type not allowed", ""

    # MIME check
    if content_type:
        if not any(content_type.startswith(p) for p in ALLOWED_MIME_PREFIXES):
            return False, "Invalid content type", ""
        if content_type == "image/jpg":
            content_type = "image/jpeg"

    # Magic-byte check (authoritative)
    detected = _detect_ext(data)
    if detected is None:
        return False, "File is not a valid image", ""

    # Name extension must be allowlisted (already checked). Content wins for
    # the stored extension so PNG-in-.jpg (common on mobile) still works.
    final_ext = detected if detected != ".jpeg" else ".jpg"
    return True, "", final_ext


def _safe_subfolder(subfolder: str) -> str:
    """Normalize subfolder to an allowed name (no path traversal)."""
    sub = (subfolder or "").strip().strip("/\\").replace("\\", "/")
    # Reject any traversal attempts
    if ".." in sub or sub.startswith("/") or ":" in sub:
        return "temp"
    # Take only first path segment if nested
    first = sub.split("/")[0].lower()
    if first in ALLOWED_SUBFOLDERS:
        return first
    return "temp"


def _safe_filename(filename: str, ext: str) -> str:
    """UUID-based unique filename; strips any path components."""
    stem = Path(filename).stem if filename else ""
    # Keep only alphanumerics, dash, underscore from original stem
    clean = re.sub(r"[^A-Za-z0-9_-]", "", stem)[:40]
    unique = uuid.uuid4().hex
    if clean:
        return f"{clean}_{unique}{ext}"
    return f"{unique}{ext}"


def relative_upload_path(subfolder: str, filename: str) -> str:
    """Relative path stored in PostgreSQL, e.g. /uploads/products/abc.jpg"""
    sub = _safe_subfolder(subfolder)
    return f"/uploads/{sub}/{filename}"


def save_upload(
    data: bytes,
    filename: str = "",
    subfolder: str = "temp",
    content_type: Optional[str] = None,
) -> str:
    """
    Validate and save image bytes under backend/uploads/<subfolder>/.
    Returns a relative public path (/uploads/...) safe to store in the DB.
    Never returns absolute filesystem paths.
    """
    ok, err, ext = validate_image_upload(data, filename, content_type)
    if not ok:
        raise ValueError(err)

    ensure_upload_dirs()
    sub = _safe_subfolder(subfolder)
    target_dir = UPLOADS_DIR / sub
    target_dir.mkdir(parents=True, exist_ok=True)

    safe_name = _safe_filename(filename, ext)
    path = (target_dir / safe_name).resolve()

    # Path traversal guard: resolved path must stay inside uploads/
    uploads_root = UPLOADS_DIR.resolve()
    if not str(path).startswith(str(uploads_root) + "/") and path.parent != uploads_root:
        if not str(path).startswith(str(uploads_root)):
            raise ValueError("Invalid upload path")

    path.write_bytes(data)
    rel = relative_upload_path(sub, safe_name)
    logger.info("Saved upload %s (%d bytes)", rel, len(data))
    return rel


def delete_upload(url_path: str) -> bool:
    """Delete a previously saved upload given its public relative/absolute URL."""
    if not url_path or "/uploads/" not in url_path:
        return False
    rel = url_path.split("/uploads/", 1)[1]
    # Normalize and reject traversal
    rel = rel.split("?")[0].split("#")[0]
    if ".." in rel or rel.startswith("/"):
        return False
    path = (UPLOADS_DIR / rel).resolve()
    uploads_root = UPLOADS_DIR.resolve()
    if not str(path).startswith(str(uploads_root)):
        return False
    try:
        if path.is_file():
            path.unlink()
            return True
    except OSError as e:
        logger.warning("delete_upload failed: %s", e)
    return False


def public_url(filename: str, subfolder: str = "temp") -> str:
    sub = _safe_subfolder(subfolder)
    relative = f"/uploads/{sub}/{filename}"
    base = settings.base_url
    return f"{base}{relative}" if base else relative


def resolve_public_path(url_path: str) -> Optional[Path]:
    """Map a public /uploads/... path to a filesystem Path (path-traversal safe)."""
    if not url_path or "/uploads/" not in url_path:
        return None
    rel = url_path.split("/uploads/", 1)[1].split("?")[0]
    if ".." in rel:
        return None
    path = (UPLOADS_DIR / rel).resolve()
    if not str(path).startswith(str(UPLOADS_DIR.resolve())):
        return None
    return path if path.is_file() else None
