"""HastKala AI Product Photography Studio API router."""

from __future__ import annotations

import io
import json
import logging
import uuid
import zipfile
from typing import List, Optional

from fastapi import (
    APIRouter,
    BackgroundTasks,
    File,
    Form,
    Header,
    HTTPException,
    Query,
    UploadFile,
)
from fastapi.responses import StreamingResponse
from PIL import Image

from app.api.ai import ALLOWED_TYPES, MAX_SIZE, fix_orientation
from app.product_studio.image_generator import generate_image_for_role
from app.product_studio.marketplace_presets import (
    MARKETPLACE_PRESETS,
    get_marketplace_preset,
    get_role_guidelines,
)
from app.product_studio.schemas import (
    AddImageSlotRequest,
    AnalyzeRequest,
    AssignRolesRequest,
    GenerateRequest,
    ImageEditRequest,
    ImageHistoryEntry,
    ImageRegenerateRequest,
    ImageRole,
    ImageStatus,
    MarketplaceId,
    ReorderImagesRequest,
    StudioImageCard,
    StudioProject,
    VerifiedProductFacts,
)
from app.product_studio.storage_repo import (
    create_job,
    get_job,
    get_project,
    list_projects,
    make_thumbnail,
    resolve_local_image_path,
    save_project,
    save_studio_image_file,
    update_job,
    utc_now_iso,
)
from app.product_studio.validator import validate_studio_image
from app.product_studio.vision import analyze_product_images

logger = logging.getLogger("hastkala.product_studio.routes")
router = APIRouter(prefix="/api/product-studio", tags=["Product Studio"])

MAX_INITIAL_UPLOADS = 10
MAX_PROJECT_SLOTS = 20


def _resolve_user_id(x_user_id: Optional[str]) -> str:
    return (x_user_id or "anonymous").strip() or "anonymous"


def _find_card(project_id: Optional[str], image_id: str, user_id: str) -> tuple[StudioProject, StudioImageCard]:
    if project_id:
        proj = get_project(project_id, user_id=user_id)
        if not proj:
            raise HTTPException(status_code=404, detail="Project not found.")
        for card in proj.images:
            if card.id == image_id:
                return proj, card
        raise HTTPException(status_code=404, detail="Image card not found.")

    for proj in list_projects(user_id=user_id):
        for card in proj.images:
            if card.id == image_id:
                return proj, card
    raise HTTPException(status_code=404, detail="Image card not found.")


def _load_pil(url_or_path: str) -> Image.Image:
    p = resolve_local_image_path(url_or_path)
    if not p.exists():
        raise FileNotFoundError(f"Image file missing on server: {p}")
    return Image.open(p).convert("RGB")


def _process_single_card(project: StudioProject, card: StudioImageCard, seed: int = 42) -> None:
    """Process one image card independently, catching errors without affecting other cards."""
    try:
        card.status = ImageStatus.PROCESSING
        card.error_message = None
        save_project(project)

        orig_img = _load_pil(card.original_url)
        color_desc = (project.analysis.main_colour if project.analysis else "") or "natural artisan"

        generated_img, operation = generate_image_for_role(
            original_img=orig_img,
            role=card.role,
            marketplace=project.marketplace.value,
            category=project.category,
            facts=project.verified_facts,
            custom_instructions=card.custom_instructions,
            edit_params=card.edit_params,
            color_desc=color_desc,
            seed=seed,
        )

        hist_id = f"hist_{uuid.uuid4().hex[:8]}"
        gen_url = save_studio_image_file(project.id, card.id, f"gen_{hist_id}", generated_img, fmt="JPEG", quality=93)
        thumb_url = save_studio_image_file(project.id, card.id, f"thumb_{hist_id}", make_thumbnail(generated_img), fmt="JPEG", quality=85)

        card.status = ImageStatus.VALIDATING
        validation = validate_studio_image(
            generated_img,
            marketplace=project.marketplace.value,
            role=card.role,
            category=project.category,
        )

        entry = ImageHistoryEntry(
            id=hist_id,
            image_id=card.id,
            image_url=gen_url,
            thumbnail_url=thumb_url,
            prompt=card.custom_instructions,
            operation=operation,
            created_at=utc_now_iso(),
        )
        # Truncate redo branch if editing from an earlier history step
        if card.history and card.history_index < len(card.history) - 1:
            card.history = card.history[: card.history_index + 1]
        card.history.append(entry)
        card.history_index = len(card.history) - 1
        card.generated_url = gen_url
        card.thumbnail_url = thumb_url
        card.validation_result = validation
        card.status = ImageStatus.READY
        card.updated_at = utc_now_iso()
        save_project(project)
    except Exception as exc:
        logger.warning(f"[STUDIO] Processing card {card.id} failed: {exc}")
        card.status = ImageStatus.FAILED
        card.error_message = str(exc)
        card.updated_at = utc_now_iso()
        save_project(project)


def _run_generation_job(job_id: str, project_id: str, image_ids: Optional[List[str]]) -> None:
    proj = get_project(project_id)
    if not proj:
        update_job(job_id, status="failed", error_message="Project not found.")
        return

    targets = [
        c for c in proj.images
        if image_ids is None or c.id in image_ids
    ]
    total = len(targets)
    update_job(job_id, status="running", total=total, completed=0, progress=0)

    for idx, card in enumerate(targets):
        # Reload latest project state so user edits during queue aren't lost
        latest_proj = get_project(project_id) or proj
        latest_card = next((c for c in latest_proj.images if c.id == card.id), card)
        _process_single_card(latest_proj, latest_card, seed=42 + idx)
        pct = int(round(((idx + 1) / max(1, total)) * 100))
        update_job(job_id, completed=idx + 1, progress=pct)

    update_job(job_id, status="completed", progress=100)


@router.get("/presets")
def get_presets():
    """Return all configurable marketplace presets."""
    return {"marketplaces": list(MARKETPLACE_PRESETS.values())}


@router.post("/upload")
async def upload_images(
    files: List[UploadFile] = File(...),
    project_id: Optional[str] = Form(None),
    marketplace: MarketplaceId = Form(MarketplaceId.AMAZON_INDIA),
    category: str = Form("handicrafts"),
    product_id: Optional[str] = Form(None),
    x_user_id: Optional[str] = Header(None),
):
    """Upload 1..10 product photographs, preserving originals and generating thumbnails."""
    if not files:
        raise HTTPException(status_code=400, detail="Please upload at least 1 product image.")

    user_id = _resolve_user_id(x_user_id)
    if project_id:
        proj = get_project(project_id, user_id=user_id)
        if not proj:
            raise HTTPException(status_code=404, detail="Project not found.")
    else:
        if len(files) > MAX_INITIAL_UPLOADS:
            raise HTTPException(
                status_code=400,
                detail=f"You can upload up to {MAX_INITIAL_UPLOADS} images initially.",
            )
        now = utc_now_iso()
        proj = StudioProject(
            id=f"proj_{uuid.uuid4().hex[:10]}",
            user_id=user_id,
            product_id=product_id,
            marketplace=marketplace,
            category=category,
            status="uploaded",
            created_at=now,
            updated_at=now,
        )

    if len(proj.images) + len(files) > MAX_PROJECT_SLOTS:
        raise HTTPException(
            status_code=400,
            detail=f"Maximum {MAX_PROJECT_SLOTS} image slots allowed per project.",
        )

    default_roles = [
        ImageRole.MAIN_IMAGE,
        ImageRole.INTERIOR_VIEW,
        ImageRole.DIMENSIONS,
        ImageRole.LIFESTYLE,
        ImageRole.PRODUCT_DETAILS,
        ImageRole.PACKAGE_CONTENTS,
    ]

    for upload in files:
        ct = (upload.content_type or "").lower()
        fname = (upload.filename or "").lower()
        if ct and ct not in ALLOWED_TYPES and not any(fname.endswith(ext) for ext in (".jpg", ".jpeg", ".png", ".webp")):
            raise HTTPException(status_code=400, detail=f"Unsupported image format: {upload.filename}")

        raw = await upload.read()
        if not raw:
            raise HTTPException(status_code=400, detail=f"Empty image file: {upload.filename}")
        if len(raw) > MAX_SIZE:
            raise HTTPException(status_code=400, detail=f"Image {upload.filename} exceeds 15MB limit.")

        try:
            pil_img = fix_orientation(Image.open(io.BytesIO(raw)))
        except Exception:
            raise HTTPException(status_code=400, detail=f"Corrupt or unreadable image: {upload.filename}")

        img_id = f"img_{uuid.uuid4().hex[:10]}"
        fmt = "PNG" if pil_img.mode == "RGBA" else "JPEG"
        orig_url = save_studio_image_file(proj.id, img_id, "original", pil_img, fmt=fmt, quality=95)
        thumb_url = save_studio_image_file(proj.id, img_id, "thumb", make_thumbnail(pil_img), fmt="JPEG", quality=85)

        pos = len(proj.images)
        role = default_roles[pos] if pos < len(default_roles) else ImageRole.ALTERNATE_ANGLE
        now = utc_now_iso()
        hist_entry = ImageHistoryEntry(
            id=f"hist_{uuid.uuid4().hex[:8]}",
            image_id=img_id,
            image_url=orig_url,
            thumbnail_url=thumb_url,
            operation="upload",
            created_at=now,
        )
        proj.images.append(
            StudioImageCard(
                id=img_id,
                project_id=proj.id,
                position=pos,
                role=role,
                original_url=orig_url,
                thumbnail_url=thumb_url,
                status=ImageStatus.UPLOADED,
                history=[hist_entry],
                history_index=0,
                created_at=now,
                updated_at=now,
            )
        )

    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/analyze")
def analyze_project(req: AnalyzeRequest, x_user_id: Optional[str] = Header(None)):
    """Run AI Vision analysis across all uploaded photographs and suggest roles."""
    user_id = _resolve_user_id(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    if not proj.images:
        raise HTTPException(status_code=400, detail="Upload at least one image before analysing.")

    pil_images: List[Image.Image] = []
    for card in proj.images:
        card.status = ImageStatus.ANALYSING
        pil_images.append(_load_pil(card.original_url))
    save_project(proj)

    analysis = analyze_product_images(pil_images)
    proj.analysis = analysis
    proj.category = analysis.category or proj.category
    if not proj.verified_facts.product_name:
        proj.verified_facts.product_name = analysis.product_name_suggestion
    if not proj.verified_facts.category:
        proj.verified_facts.category = analysis.category

    cls_map = {c.get("index"): c for c in analysis.image_classifications}
    for idx, card in enumerate(proj.images):
        c = cls_map.get(idx)
        if c:
            try:
                suggested = ImageRole(c["suggested_role"])
            except Exception:
                suggested = card.role
            card.suggested_role = suggested
            card.role = suggested
            card.role_mismatch_note = c.get("role_mismatch_note") or None
        card.status = ImageStatus.READY_TO_EDIT
        card.updated_at = utc_now_iso()

    proj.status = "analysed"
    save_project(proj)
    return {"success": True, "analysis": analysis.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.post("/assign-roles")
def assign_roles(req: AssignRolesRequest, x_user_id: Optional[str] = Header(None)):
    """Confirm or change image card roles, marketplace, and verified user-provided facts."""
    user_id = _resolve_user_id(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")

    if req.marketplace:
        proj.marketplace = req.marketplace
    if req.category:
        proj.category = req.category
    if req.verified_facts:
        proj.verified_facts = req.verified_facts

    assign_map = {a.image_id: a for a in req.assignments}
    for card in proj.images:
        item = assign_map.get(card.id)
        if item:
            card.role = item.role
            card.custom_label = item.custom_label
            card.updated_at = utc_now_iso()

    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/generate")
def generate_project_images(
    req: GenerateRequest,
    background_tasks: BackgroundTasks,
    x_user_id: Optional[str] = Header(None),
):
    """Queue asynchronous generation for selected or all image cards."""
    user_id = _resolve_user_id(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")

    targets = [c for c in proj.images if req.image_ids is None or c.id in req.image_ids]
    if not targets:
        raise HTTPException(status_code=400, detail="No matching image cards to generate.")

    for c in targets:
        c.status = ImageStatus.GENERATING
        c.error_message = None
    save_project(proj)

    job = create_job(proj.id, None, "batch_generate")
    background_tasks.add_task(_run_generation_job, job["id"], proj.id, req.image_ids)
    return {"success": True, "job": job, "project": proj.model_dump(mode="json")}


@router.get("/jobs/{job_id}")
def get_job_status(job_id: str):
    job = get_job(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found.")
    return {"success": True, "job": job}


@router.get("/projects")
def get_all_projects(x_user_id: Optional[str] = Header(None)):
    user_id = _resolve_user_id(x_user_id)
    projects = list_projects(user_id=user_id)
    return {"success": True, "projects": [p.model_dump(mode="json") for p in projects]}


@router.get("/projects/{project_id}")
def get_project_details(project_id: str, x_user_id: Optional[str] = Header(None)):
    user_id = _resolve_user_id(x_user_id)
    try:
        proj = get_project(project_id, user_id=user_id)
    except PermissionError as pe:
        raise HTTPException(status_code=403, detail=str(pe))
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    return {
        "success": True,
        "project": proj.model_dump(mode="json"),
        "preset": get_marketplace_preset(proj.marketplace.value, proj.category),
    }


@router.get("/images/{image_id}")
def get_image_details(
    image_id: str,
    project_id: Optional[str] = Query(None),
    x_user_id: Optional[str] = Header(None),
):
    user_id = _resolve_user_id(x_user_id)
    proj, card = _find_card(project_id, image_id, user_id)
    return {
        "success": True,
        "image": card.model_dump(mode="json"),
        "guidelines": get_role_guidelines(proj.marketplace.value, card.role.value, proj.category),
        "marketplace": proj.marketplace.value,
    }


@router.post("/images/{image_id}/edit")
def edit_single_image(
    image_id: str,
    req: ImageEditRequest,
    project_id: Optional[str] = Query(None),
    x_user_id: Optional[str] = Header(None),
):
    """Apply independent edit, crop, background change, enhancement, undo, or redo to one card."""
    user_id = _resolve_user_id(x_user_id)
    proj, card = _find_card(project_id, image_id, user_id)

    if req.verified_facts:
        proj.verified_facts = req.verified_facts

    if req.action == "undo":
        if card.history_index > 0:
            card.history_index -= 1
            entry = card.history[card.history_index]
            card.generated_url = None if entry.operation == "upload" else entry.image_url
            card.thumbnail_url = entry.thumbnail_url or card.thumbnail_url
            card.updated_at = utc_now_iso()
            save_project(proj)
        return {"success": True, "image": card.model_dump(mode="json"), "project": proj.model_dump(mode="json")}

    if req.action == "redo":
        if card.history_index < len(card.history) - 1:
            card.history_index += 1
            entry = card.history[card.history_index]
            card.generated_url = None if entry.operation == "upload" else entry.image_url
            card.thumbnail_url = entry.thumbnail_url or card.thumbnail_url
            card.updated_at = utc_now_iso()
            save_project(proj)
        return {"success": True, "image": card.model_dump(mode="json"), "project": proj.model_dump(mode="json")}

    if req.custom_instructions is not None:
        card.custom_instructions = req.custom_instructions
    if req.background_mode is not None:
        card.edit_params["background_mode"] = req.background_mode
    if req.crop_box is not None:
        card.edit_params["crop_box"] = req.crop_box
    if req.brightness is not None:
        card.edit_params["brightness"] = req.brightness
    if req.sharpness is not None:
        card.edit_params["sharpness"] = req.sharpness
    if req.contrast is not None:
        card.edit_params["contrast"] = req.contrast
    if req.shadow_intensity is not None:
        card.edit_params["shadow_intensity"] = req.shadow_intensity
    if req.coverage is not None:
        card.edit_params["coverage"] = req.coverage

    _process_single_card(proj, card, seed=42 + len(card.history))
    return {"success": True, "image": card.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.post("/images/{image_id}/regenerate")
def regenerate_single_image(
    image_id: str,
    req: ImageRegenerateRequest,
    background_tasks: BackgroundTasks,
    project_id: Optional[str] = Query(None),
    x_user_id: Optional[str] = Header(None),
):
    """Regenerate a single image card without affecting any other card."""
    user_id = _resolve_user_id(x_user_id)
    proj, card = _find_card(project_id, image_id, user_id)

    if req.custom_instructions is not None:
        card.custom_instructions = req.custom_instructions
    if req.background_prompt:
        card.custom_instructions = req.background_prompt
    if req.verified_facts:
        proj.verified_facts = req.verified_facts

    card.status = ImageStatus.GENERATING
    card.error_message = None
    save_project(proj)

    job = create_job(proj.id, card.id, "regenerate_image")

    def _run():
        update_job(job["id"], status="running", total=1, completed=0, progress=20)
        latest_proj = get_project(proj.id) or proj
        latest_card = next((c for c in latest_proj.images if c.id == card.id), card)
        _process_single_card(latest_proj, latest_card, seed=req.seed or (100 + len(latest_card.history)))
        update_job(job["id"], status="completed", total=1, completed=1, progress=100)

    background_tasks.add_task(_run)
    return {"success": True, "job": job, "image": card.model_dump(mode="json")}


@router.post("/images/{image_id}/validate")
def validate_single_image(
    image_id: str,
    project_id: Optional[str] = Query(None),
    x_user_id: Optional[str] = Header(None),
):
    """Run marketplace compliance validation on one image card."""
    user_id = _resolve_user_id(x_user_id)
    proj, card = _find_card(project_id, image_id, user_id)
    target_url = card.generated_url or card.original_url
    img = _load_pil(target_url)
    validation = validate_studio_image(
        img,
        marketplace=proj.marketplace.value,
        role=card.role,
        category=proj.category,
    )
    card.validation_result = validation
    card.updated_at = utc_now_iso()
    save_project(proj)
    return {"success": True, "validation": validation.model_dump(mode="json"), "image": card.model_dump(mode="json")}


@router.delete("/images/{image_id}")
def delete_single_image(
    image_id: str,
    project_id: Optional[str] = Query(None),
    x_user_id: Optional[str] = Header(None),
):
    user_id = _resolve_user_id(x_user_id)
    proj, card = _find_card(project_id, image_id, user_id)
    proj.images = [c for c in proj.images if c.id != card.id]
    for idx, c in enumerate(proj.images):
        c.position = idx
    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/images/reorder")
def reorder_images(req: ReorderImagesRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _resolve_user_id(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")

    by_id = {c.id: c for c in proj.images}
    new_list: List[StudioImageCard] = []
    for iid in req.ordered_image_ids:
        if iid in by_id:
            new_list.append(by_id.pop(iid))
    new_list.extend(by_id.values())
    for idx, c in enumerate(new_list):
        c.position = idx
        c.updated_at = utc_now_iso()
    proj.images = new_list
    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/images/add")
def add_image_slot(req: AddImageSlotRequest, x_user_id: Optional[str] = Header(None)):
    """Create a new image card slot (or duplicate an existing card)."""
    user_id = _resolve_user_id(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    if len(proj.images) >= MAX_PROJECT_SLOTS:
        raise HTTPException(status_code=400, detail=f"Maximum {MAX_PROJECT_SLOTS} slots reached.")
    if not proj.images:
        raise HTTPException(status_code=400, detail="Upload an image first before duplicating a slot.")

    source = next((c for c in proj.images if c.id == req.source_image_id), proj.images[0])
    now = utc_now_iso()
    new_id = f"img_{uuid.uuid4().hex[:10]}"
    new_card = StudioImageCard(
        id=new_id,
        project_id=proj.id,
        position=len(proj.images),
        role=req.role,
        custom_label=req.custom_label,
        original_url=source.original_url,
        thumbnail_url=source.thumbnail_url,
        generated_url=None,
        status=ImageStatus.READY_TO_EDIT,
        custom_instructions=req.custom_instructions,
        history=[
            ImageHistoryEntry(
                id=f"hist_{uuid.uuid4().hex[:8]}",
                image_id=new_id,
                image_url=source.original_url,
                thumbnail_url=source.thumbnail_url,
                operation="slot_added",
                created_at=now,
            )
        ],
        history_index=0,
        created_at=now,
        updated_at=now,
    )
    proj.images.append(new_card)
    save_project(proj)
    return {"success": True, "image": new_card.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.get("/export/{project_id}")
def export_project_zip(
    project_id: str,
    force: bool = Query(False),
    include_metadata: bool = Query(True),
    x_user_id: Optional[str] = Header(None),
):
    """Export ordered gallery images and optional listing_metadata.json as a ZIP archive."""
    user_id = _resolve_user_id(x_user_id)
    proj = get_project(project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    if not proj.images:
        raise HTTPException(status_code=400, detail="No images in project to export.")

    hard_failures = [
        {
            "image_id": c.id,
            "position": c.position + 1,
            "role": c.role.value,
            "checks": [chk.message for chk in c.validation_result.checks if chk.is_hard_failure],
        }
        for c in proj.images
        if c.validation_result and c.validation_result.has_hard_failures
    ]
    if hard_failures and not force:
        raise HTTPException(
            status_code=409,
            detail={
                "message": "Unresolved hard compliance failures found. Pass force=true to confirm export.",
                "hard_failures": hard_failures,
            },
        )

    role_titles = {
        "main_image": "Main_Image",
        "interior_view": "Interior",
        "dimensions": "Dimensions",
        "lifestyle": "Lifestyle",
        "product_details": "Product_Details",
        "package_contents": "Package_Contents",
        "usage_instructions": "Usage_Instructions",
        "product_benefits": "Product_Benefits",
        "alternate_angle": "Alternate_Angle",
    }

    zip_buf = io.BytesIO()
    manifest_images = []
    with zipfile.ZipFile(zip_buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for idx, card in enumerate(sorted(proj.images, key=lambda x: x.position), start=1):
            src_url = card.generated_url or card.original_url
            img = _load_pil(src_url)
            out_buf = io.BytesIO()
            img.save(out_buf, format="JPEG", quality=94)
            role_slug = role_titles.get(card.role.value, card.role.value.title())
            filename = f"Hastkala_Product_Export/{idx:02d}_{role_slug}.jpg"
            zf.writestr(filename, out_buf.getvalue())
            manifest_images.append({
                "position": idx,
                "filename": f"{idx:02d}_{role_slug}.jpg",
                "role": card.role.value,
                "custom_label": card.custom_label,
                "status": card.status.value,
                "validation_status": card.validation_result.status if card.validation_result else "not_validated",
            })

        if include_metadata:
            metadata = {
                "project_id": proj.id,
                "marketplace": proj.marketplace.value,
                "category": proj.category,
                "verified_facts": proj.verified_facts.model_dump(mode="json"),
                "analysis": proj.analysis.model_dump(mode="json") if proj.analysis else None,
                "images": manifest_images,
                "exported_at": utc_now_iso(),
            }
            zf.writestr("Hastkala_Product_Export/listing_metadata.json", json.dumps(metadata, indent=2))

    zip_buf.seek(0)
    return StreamingResponse(
        zip_buf,
        media_type="application/zip",
        headers={"Content-Disposition": f'attachment; filename="Hastkala_Product_Export_{proj.id}.zip"'},
    )
