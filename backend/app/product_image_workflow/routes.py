"""FastAPI router for HastKala Smart Product Image Capture & Workflow Engine."""

from __future__ import annotations

import io
import json
import logging
import zipfile
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, File, Form, Header, HTTPException, Query, UploadFile
from fastapi.responses import StreamingResponse
from PIL import Image

from app.api.ai import ALLOWED_TYPES, MAX_SIZE, fix_orientation
from app.product_image_workflow.category_templates import (
    CATEGORIES,
    get_category_template_slots,
)
from app.product_image_workflow.marketplace_rules import (
    get_marketplace_summary,
    get_slot_marketplace_restrictions,
)
from app.product_image_workflow.quality_assistant import review_workflow_quality
from app.product_image_workflow.quality_checker import inspect_image_quality
from app.product_image_workflow.schemas import (
    AddSlotRequest,
    CaptureGuidance,
    CompleteWorkflowRequest,
    CreateWorkflowRequest,
    ProcessImageRequest,
    ReorderSlotsRequest,
    SaveTemplateRequest,
    SlotActionRequest,
    SlotStatus,
    UpdateSlotMetaRequest,
    WorkflowEditEntry,
    WorkflowProject,
    WorkflowSlot,
    WorkflowTemplate,
)
from app.product_image_workflow.storage_repo import (
    download_image_if_remote,
    get_project,
    get_template,
    list_projects,
    list_templates,
    new_id,
    resolve_workflow_image_path,
    save_project,
    save_template,
    save_workflow_image,
    utc_now,
)
from app.product_studio.image_generator import generate_image_for_role
from app.product_studio.schemas import ImageRole, VerifiedProductFacts
from app.product_studio.storage_repo import make_thumbnail
from app.product_studio.validator import validate_studio_image
from app.product_studio.vision import analyze_product_images

router = APIRouter(prefix="/api/image-workflow", tags=["Image Workflow"])
logger = logging.getLogger("hastkala.image_workflow.routes")


def _uid(x_user_id: Optional[str]) -> str:
    return (x_user_id or "anonymous").strip() or "anonymous"


def _find_slot(project_id: str, slot_id: str, user_id: str) -> tuple[WorkflowProject, WorkflowSlot]:
    try:
        proj = get_project(project_id, user_id=user_id)
    except PermissionError as pe:
        raise HTTPException(status_code=403, detail=str(pe))
    if not proj:
        raise HTTPException(status_code=404, detail="Workflow project not found.")
    for s in proj.slots:
        if s.id == slot_id:
            return proj, s
    raise HTTPException(status_code=404, detail="Image slot not found.")


def _load_pil(url: str, mode: str = "RGB") -> Image.Image:
    p = download_image_if_remote(url)
    if not p.exists():
        raise FileNotFoundError(f"Image not found: {p}")
    return Image.open(p).convert(mode)


def _build_slot(
    project_id: str,
    seq: int,
    spec: Dict[str, Any],
    marketplace: str,
    category: str,
) -> WorkflowSlot:
    now = utc_now()
    role = str(spec.get("role", "alternate_angle"))
    g = spec.get("guidance") or spec.get("capture_instructions") or {}
    guidance = CaptureGuidance(
        angle=g.get("angle", "Straight-on front angle"),
        positioning=g.get("positioning", "Center the product cleanly"),
        distance=g.get("distance", "2 feet away"),
        lighting=g.get("lighting", "Bright diffused natural daylight"),
        background=g.get("background", "Plain light neutral surface"),
        must_be_visible=g.get("must_be_visible", "Full product clearly visible"),
        avoid=g.get("avoid", "Blur, harsh shadows, or cropped edges"),
        reference_example=g.get("reference_example", "Clean centered product shot"),
    )
    return WorkflowSlot(
        id=new_id("slot"),
        project_id=project_id,
        sequence=seq,
        role=role,
        title=str(spec.get("title", "Product View")),
        suggested_title=str(spec.get("title", "Product View")),
        capture_instructions=guidance,
        reference_example=guidance.reference_example,
        marketplace_restrictions=get_slot_marketplace_restrictions(marketplace, role, category),
        quality_requirements={"min_resolution": 600, "check_blur": True, "check_exposure": True},
        required=bool(spec.get("required", seq == 0)),
        status=SlotStatus.PENDING_CAPTURE,
        created_at=now,
        updated_at=now,
    )


@router.get("/categories")
def get_categories():
    return {"categories": CATEGORIES}


@router.post("/create")
def create_workflow(req: CreateWorkflowRequest, x_user_id: Optional[str] = Header(None)):
    """Create a category-aware, marketplace-configured product image workflow."""
    user_id = _uid(x_user_id)
    proj_id = new_id("wf")
    now = utc_now()

    if req.template_id:
        tpl = get_template(req.template_id)
        if not tpl:
            raise HTTPException(status_code=404, detail="Workflow template not found.")
        slot_specs = tpl.slots
        category = req.category or tpl.category
        marketplace = req.marketplace or tpl.marketplace
    else:
        category = req.category
        marketplace = req.marketplace
        slot_specs = get_category_template_slots(category, req.preferred_count)

    slots = [
        _build_slot(proj_id, idx, spec, marketplace, category)
        for idx, spec in enumerate(slot_specs)
    ]

    proj = WorkflowProject(
        id=proj_id,
        user_id=user_id,
        product_name=req.product_name,
        category=category,
        subcategory=req.subcategory,
        marketplace=marketplace,
        preferred_count=len(slots),
        template_id=req.template_id,
        status="building",
        slots=slots,
        created_at=now,
        updated_at=now,
    )
    save_project(proj)
    return {
        "success": True,
        "project": proj.model_dump(mode="json"),
        "marketplace_rules": get_marketplace_summary(marketplace, category),
    }


@router.get("/templates")
def get_workflow_templates(x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    saved = [t.model_dump(mode="json") for t in list_templates(user_id=user_id)]
    defaults = [
        {
            "id": f"sys_{cat.lower().replace(' ', '_')}",
            "user_id": "system",
            "name": f"{cat} – Default 5-Slot",
            "category": cat,
            "marketplace": "amazon_india",
            "is_system": True,
            "slots": get_category_template_slots(cat, 5),
        }
        for cat in CATEGORIES
    ]
    return {"success": True, "templates": saved + defaults}


@router.post("/templates")
def save_workflow_template(req: SaveTemplateRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    slot_specs = req.slots or []
    if req.project_id:
        proj = get_project(req.project_id, user_id=user_id)
        if not proj:
            raise HTTPException(status_code=404, detail="Project not found.")
        slot_specs = [
            {
                "role": s.role,
                "title": s.title,
                "required": s.required,
                "guidance": s.capture_instructions.model_dump(mode="json"),
            }
            for s in sorted(proj.slots, key=lambda x: x.sequence)
        ]
    tpl = WorkflowTemplate(
        id=new_id("tpl"),
        user_id=user_id,
        name=req.name.strip(),
        category=req.category,
        marketplace=req.marketplace,
        is_system=False,
        slots=slot_specs,
        created_at=utc_now(),
    )
    save_template(tpl)
    return {"success": True, "template": tpl.model_dump(mode="json")}


@router.post("/upload")
async def upload_slot_photo(
    project_id: str = Form(...),
    slot_id: str = Form(...),
    file: UploadFile = File(...),
    x_user_id: Optional[str] = Header(None),
):
    """Upload or capture a photograph for a specific slot and run immediate quality inspection."""
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(project_id, slot_id, user_id)

    ct = (file.content_type or "").lower()
    fname = (file.filename or "").lower()
    if ct and ct not in ALLOWED_TYPES and not any(fname.endswith(ext) for ext in (".jpg", ".jpeg", ".png", ".webp")):
        raise HTTPException(status_code=400, detail="Unsupported image format. Use JPEG, PNG, or WebP.")

    raw = await file.read()
    if not raw:
        raise HTTPException(status_code=400, detail="Uploaded image is empty.")
    if len(raw) > MAX_SIZE:
        raise HTTPException(status_code=400, detail="Image exceeds 15MB limit.")

    try:
        pil_img = fix_orientation(Image.open(io.BytesIO(raw)))
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid or corrupt image.")

    fmt = "PNG" if pil_img.mode == "RGBA" else "JPEG"
    orig_url = save_workflow_image(proj.id, slot.id, "original", pil_img, fmt=fmt, quality=95)
    thumb_url = save_workflow_image(proj.id, slot.id, "thumb", make_thumbnail(pil_img), fmt="JPEG", quality=85)

    quality = inspect_image_quality(pil_img, category=proj.category, role=slot.role)
    slot.original_url = orig_url
    slot.thumbnail_url = thumb_url
    slot.processed_url = None
    slot.quality_report = quality
    slot.status = SlotStatus.QUALITY_APPROVED if quality.passed else SlotStatus.QUALITY_CHECK_FAILED
    slot.history = [
        WorkflowEditEntry(
            id=new_id("hist"),
            slot_id=slot.id,
            image_url=orig_url,
            operation="capture",
            created_at=utc_now(),
        )
    ]
    slot.history_index = 0

    # Automatically remove background on EVERY uploaded/captured photo and save cutout PNG
    has_dims = any(
        proj.verified_facts.get(k) is not None
        for k in ("length_cm", "width_cm", "height_cm", "weight_grams")
    )
    try:
        from app.product_studio.background_removal import (
            extract_product_cutout,
            frame_main_image_for_marketplace,
        )

        cutout_rgba, _ = extract_product_cutout(pil_img.convert("RGB"))
        slot.cutout_url = save_workflow_image(proj.id, slot.id, "cutout", cutout_rgba, fmt="PNG")

        if slot.role == "dimensions" and has_dims:
            target_role = ImageRole.DIMENSIONS
            facts = VerifiedProductFacts(
                product_name=proj.product_name or None,
                category=proj.category,
                **{
                    k: v
                    for k, v in proj.verified_facts.items()
                    if k in VerifiedProductFacts.model_fields and k not in ("product_name", "category")
                },
            )
            out_img, op = generate_image_for_role(
                original_img=pil_img.convert("RGB"),
                role=target_role,
                marketplace=proj.marketplace,
                category=proj.category,
                facts=facts,
            )
        else:
            out_img = frame_main_image_for_marketplace(cutout_rgba, target_coverage=0.85, canvas_size=1200)
            op = "auto_bg_removed"

        hid = new_id("hist")
        proc_url = save_workflow_image(proj.id, slot.id, f"proc_{hid}", out_img, fmt="JPEG", quality=93)
        thumb_proc = save_workflow_image(proj.id, slot.id, f"thumb_{hid}", make_thumbnail(out_img), fmt="JPEG", quality=85)
        slot.processed_url = proc_url
        slot.thumbnail_url = thumb_proc
        slot.history.append(
            WorkflowEditEntry(id=hid, slot_id=slot.id, image_url=proc_url, operation=op, created_at=utc_now())
        )
        slot.history_index = len(slot.history) - 1
        if quality.passed and (slot.sequence == 0 or slot.role in ("main_image", "dimensions")):
            slot.status = SlotStatus.EDITING
    except Exception as exc:
        logger.warning(f"[IMAGE WORKFLOW] Auto bg removal skipped on upload for {slot.id}: {exc}")

    slot.updated_at = utc_now()
    proj.status = "capturing"
    save_project(proj)

    return {
        "success": True,
        "slot": slot.model_dump(mode="json"),
        "quality_report": quality.model_dump(mode="json"),
        "project": proj.model_dump(mode="json"),
    }


@router.post("/upload-batch")
async def upload_batch_photos(
    project_id: str = Form(...),
    files: List[UploadFile] = File(...),
    auto_process: bool = Form(True),
    x_user_id: Optional[str] = Header(None),
):
    """Upload one or multiple gallery images without a fixed 5-image limit."""
    user_id = _uid(x_user_id)
    try:
        proj = get_project(project_id, user_id=user_id)
    except PermissionError as pe:
        raise HTTPException(status_code=403, detail=str(pe))
    if not proj:
        raise HTTPException(status_code=404, detail="Workflow project not found.")
    if not files:
        raise HTTPException(status_code=400, detail="Please select at least 1 image.")
    if len(proj.slots) + len(files) > 30:
        raise HTTPException(status_code=400, detail="Maximum 30 images allowed per product.")

    for upload in files:
        ct = (upload.content_type or "").lower()
        fname = (upload.filename or "").lower()
        if ct and ct not in ALLOWED_TYPES and not any(fname.endswith(ext) for ext in (".jpg", ".jpeg", ".png", ".webp")):
            raise HTTPException(status_code=400, detail=f"Unsupported image format: {upload.filename}")
        raw = await upload.read()
        if not raw or len(raw) > MAX_SIZE:
            raise HTTPException(status_code=400, detail=f"Invalid or oversized image: {upload.filename}")
        pil_img = fix_orientation(Image.open(io.BytesIO(raw)))

        # Fill first pending slot if available, else append a new flexible slot
        target = next((s for s in proj.slots if not s.original_url), None)
        if target is None:
            target = _build_slot(
                proj.id,
                len(proj.slots),
                {"role": "alternate_angle", "title": f"Photo {len(proj.slots) + 1}", "required": False},
                proj.marketplace,
                proj.category,
            )
            proj.slots.append(target)

        fmt = "PNG" if pil_img.mode == "RGBA" else "JPEG"
        orig_url = save_workflow_image(proj.id, target.id, "original", pil_img, fmt=fmt, quality=95)
        thumb_url = save_workflow_image(proj.id, target.id, "thumb", make_thumbnail(pil_img), fmt="JPEG", quality=85)
        quality = inspect_image_quality(pil_img, category=proj.category, role=target.role)

        target.original_url = orig_url
        target.thumbnail_url = thumb_url
        target.quality_report = quality
        target.status = SlotStatus.QUALITY_APPROVED if quality.passed else SlotStatus.QUALITY_CHECK_FAILED
        target.history = [
            WorkflowEditEntry(
                id=new_id("hist"),
                slot_id=target.id,
                image_url=orig_url,
                operation="upload",
                created_at=utc_now(),
            )
        ]
        target.history_index = 0
        target.updated_at = utc_now()

        if auto_process:
            try:
                from app.product_studio.background_removal import (
                    extract_product_cutout,
                    frame_main_image_for_marketplace,
                )

                cutout_rgba, _ = extract_product_cutout(pil_img.convert("RGB"))
                target.cutout_url = save_workflow_image(proj.id, target.id, "cutout", cutout_rgba, fmt="PNG")
                out_img = frame_main_image_for_marketplace(cutout_rgba, target_coverage=0.85, canvas_size=1200)
                hid = new_id("hist")
                proc_url = save_workflow_image(proj.id, target.id, f"proc_{hid}", out_img, fmt="JPEG", quality=93)
                target.processed_url = proc_url
                target.thumbnail_url = save_workflow_image(
                    proj.id, target.id, f"thumb_{hid}", make_thumbnail(out_img), fmt="JPEG", quality=85
                )
                target.history.append(
                    WorkflowEditEntry(
                        id=hid,
                        slot_id=target.id,
                        image_url=proc_url,
                        operation="auto_bg_removed",
                        created_at=utc_now(),
                    )
                )
                target.history_index = len(target.history) - 1
                target.status = SlotStatus.EDITING
            except Exception as exc:
                logger.warning(f"[IMAGE WORKFLOW] Batch auto bg removal skipped for {target.id}: {exc}")

    proj.status = "capturing"
    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/upload-accessory")
async def upload_accessory_photo(
    project_id: str = Form(...),
    slot_id: str = Form(...),
    remove_bg: bool = Form(True),
    file: UploadFile = File(...),
    x_user_id: Optional[str] = Header(None),
):
    """Upload a separate photo for an included item or free gift, optionally removing its background."""
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(project_id, slot_id, user_id)
    contents = await file.read()
    if not contents:
        raise HTTPException(status_code=400, detail="Uploaded accessory file is empty.")
    try:
        img = fix_orientation(Image.open(io.BytesIO(contents)))
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid image file.")

    kind = f"acc_{new_id('it')}"
    if remove_bg:
        from app.product_studio.background_removal import extract_product_cutout
        cutout, _ = extract_product_cutout(img)
        url = save_workflow_image(proj.id, slot.id, kind, cutout, fmt="PNG")
    else:
        url = save_workflow_image(proj.id, slot.id, kind, img.convert("RGB"), fmt="JPEG", quality=92)
    return {"success": True, "image_url": url}


@router.post("/quality-check")
def rerun_quality_check(req: SlotActionRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(req.project_id, req.slot_id, user_id)
    if not slot.original_url:
        raise HTTPException(status_code=400, detail="No captured image in this slot.")
    img = _load_pil(slot.original_url)
    quality = inspect_image_quality(img, category=proj.category, role=slot.role)
    slot.quality_report = quality
    slot.status = SlotStatus.QUALITY_APPROVED if quality.passed else SlotStatus.QUALITY_CHECK_FAILED
    slot.updated_at = utc_now()
    save_project(proj)
    return {"success": True, "quality_report": quality.model_dump(mode="json"), "slot": slot.model_dump(mode="json")}


@router.post("/analyze-product")
def analyze_workflow_product(project_id: str = Query(...), x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj = get_project(project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    imgs = [_load_pil(s.original_url) for s in proj.slots if s.original_url]
    if not imgs:
        raise HTTPException(status_code=400, detail="Capture at least one image before AI product analysis.")
    analysis = analyze_product_images(imgs)
    proj.ai_analysis = analysis.model_dump(mode="json")
    save_project(proj)
    return {"success": True, "analysis": proj.ai_analysis, "project": proj.model_dump(mode="json")}


@router.post("/assign-roles")
def assign_workflow_roles(
    project_id: str,
    assignments: List[Dict[str, Any]],
    x_user_id: Optional[str] = Header(None),
):
    user_id = _uid(x_user_id)
    proj = get_project(project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    by_id = {a["slot_id"]: a for a in assignments if "slot_id" in a}
    for slot in proj.slots:
        if slot.id in by_id:
            a = by_id[slot.id]
            if a.get("role"):
                slot.role = str(a["role"])
                slot.marketplace_restrictions = get_slot_marketplace_restrictions(
                    proj.marketplace, slot.role, proj.category
                )
            if a.get("title"):
                slot.title = str(a["title"])
            if "required" in a:
                slot.required = bool(a["required"])
            if a.get("capture_instructions") and isinstance(a["capture_instructions"], dict):
                slot.capture_instructions = CaptureGuidance(**a["capture_instructions"])
            slot.updated_at = utc_now()
    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/facts")
def save_verified_facts(
    payload: Dict[str, Any],
    x_user_id: Optional[str] = Header(None),
):
    user_id = _uid(x_user_id)
    project_id = str(payload.get("project_id") or "")
    verified_facts = payload.get("verified_facts") or {}
    proj = get_project(project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    proj.verified_facts.update(verified_facts)
    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/process-image")
def process_slot_image(req: ProcessImageRequest, x_user_id: Optional[str] = Header(None)):
    """Independently edit/process one slot (bg removal, lighting, crop, rotate, lifestyle, undo/redo)."""
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(req.project_id, req.slot_id, user_id)

    if req.verified_facts:
        proj.verified_facts.update(req.verified_facts)

    if req.action == "undo":
        if slot.history_index > 0:
            slot.history_index -= 1
            e = slot.history[slot.history_index]
            slot.processed_url = None if e.operation == "capture" else e.image_url
            slot.updated_at = utc_now()
            save_project(proj)
        return {"success": True, "slot": slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}

    if req.action == "redo":
        if slot.history_index < len(slot.history) - 1:
            slot.history_index += 1
            e = slot.history[slot.history_index]
            slot.processed_url = None if e.operation == "capture" else e.image_url
            slot.updated_at = utc_now()
            save_project(proj)
        return {"success": True, "slot": slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}

    if req.action == "restore_original":
        slot.processed_url = None
        slot.edit_params = {}
        slot.status = SlotStatus.CAPTURED
        slot.updated_at = utc_now()
        if slot.history:
            slot.history_index = 0
        save_project(proj)
        return {"success": True, "slot": slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}

    if not slot.original_url:
        fallback_src = next((s for s in proj.slots if s.original_url), None)
        if fallback_src and slot.role in ("dimensions", "package_contents", "usage_instructions", "product_benefits", "lifestyle"):
            slot.original_url = fallback_src.original_url
            slot.thumbnail_url = fallback_src.thumbnail_url
            if fallback_src.cutout_url and not slot.cutout_url:
                slot.cutout_url = fallback_src.cutout_url
        else:
            raise HTTPException(status_code=400, detail="Capture or upload an image for this slot first.")

    slot.status = SlotStatus.PROCESSING
    save_project(proj)

    if req.custom_instructions is not None:
        slot.custom_instructions = req.custom_instructions
    if req.background_mode is not None:
        slot.edit_params["background_mode"] = req.background_mode
    if req.crop_box is not None:
        slot.edit_params["crop_box"] = req.crop_box
    if req.rotation_deg is not None:
        slot.edit_params["rotation_deg"] = req.rotation_deg
    if req.brightness is not None:
        slot.edit_params["brightness"] = req.brightness
    if req.sharpness is not None:
        slot.edit_params["sharpness"] = req.sharpness
    if req.contrast is not None:
        slot.edit_params["contrast"] = req.contrast
    if req.coverage is not None:
        slot.edit_params["coverage"] = req.coverage
    if req.offset_x is not None:
        slot.edit_params["offset_x"] = req.offset_x
    if req.offset_y is not None:
        slot.edit_params["offset_y"] = req.offset_y
    if req.dimension_style is not None:
        slot.edit_params["dimension_style"] = req.dimension_style
    if req.included_items is not None:
        slot.edit_params["included_items"] = req.included_items
    if req.included_layout is not None:
        slot.edit_params["included_layout"] = req.included_layout
    if req.selected_accessory_index is not None:
        slot.edit_params["selected_accessory_index"] = req.selected_accessory_index
    if req.included_bg_color is not None:
        slot.edit_params["included_bg_color"] = req.included_bg_color

    orig_img = _load_pil(slot.original_url)
    rot = int(slot.edit_params.get("rotation_deg") or 0) % 360
    if rot:
        orig_img = orig_img.rotate(-rot, expand=True)

    try:
        role_enum = ImageRole(slot.role)
    except Exception:
        role_enum = ImageRole.ALTERNATE_ANGLE

    # Always ensure clean background-removed cutout PNG exists for cutout-based roles
    if not slot.cutout_url and role_enum in (
        ImageRole.MAIN_IMAGE,
        ImageRole.DIMENSIONS,
        ImageRole.PACKAGE_CONTENTS,
        ImageRole.USAGE_INSTRUCTIONS,
        ImageRole.PRODUCT_BENEFITS,
    ):
        try:
            from app.product_studio.background_removal import extract_product_cutout

            cutout_rgba, _ = extract_product_cutout(_load_pil(slot.original_url).convert("RGB"))
            slot.cutout_url = save_workflow_image(proj.id, slot.id, "cutout", cutout_rgba, fmt="PNG")
        except Exception as exc:
            logger.warning(f"[IMAGE WORKFLOW] Cutout extraction skipped for {slot.id}: {exc}")

    facts = VerifiedProductFacts(
        product_name=proj.product_name or None,
        category=proj.category,
        **{
            k: v
            for k, v in proj.verified_facts.items()
            if k in VerifiedProductFacts.model_fields and k not in ("product_name", "category")
        },
    )

    item_images: Dict[str, Image.Image] = {}
    for it in slot.edit_params.get("included_items") or []:
        if isinstance(it, dict) and it.get("image_url") and it.get("id"):
            try:
                item_images[str(it["id"])] = _load_pil(str(it["image_url"]), mode="RGBA")
            except Exception:
                pass

    color_desc = (proj.ai_analysis or {}).get("main_colour") or "natural artisan"
    try:
        out_img, operation = generate_image_for_role(
            original_img=orig_img,
            role=role_enum,
            marketplace=proj.marketplace,
            category=proj.category,
            facts=facts,
            custom_instructions=slot.custom_instructions,
            edit_params=slot.edit_params,
            color_desc=color_desc,
            seed=42 + len(slot.history),
            item_images=item_images,
        )
    except ValueError as ve:
        logger.warning(f"[IMAGE WORKFLOW] Validation/input error on slot {slot.id}: {ve}")
        slot.status = SlotStatus.CAPTURED
        save_project(proj)
        raise HTTPException(
            status_code=400,
            detail={
                "error_code": "MISSING_INPUT",
                "user_message_en": str(ve),
                "user_message_hi": "फोटो तैयार करने के लिए जरूरी जानकारी या माप डालिए।",
            },
        )
    except Exception as exc:
        logger.exception(f"[IMAGE WORKFLOW] Processing failed for slot {slot.id}: {exc}")
        slot.status = SlotStatus.CAPTURED
        save_project(proj)
        raise HTTPException(
            status_code=500,
            detail={
                "error_code": "PROCESSING_FAILED",
                "user_message_en": "There was a problem preparing your photo. Please try again. Your original photo is safe.",
                "user_message_hi": "फोटो तैयार करते समय थोड़ी समस्या आई है। कृपया दोबारा कोशिश करें। आपकी original फोटो सुरक्षित है।",
            },
        )

    hist_id = new_id("hist")
    proc_url = save_workflow_image(proj.id, slot.id, f"proc_{hist_id}", out_img, fmt="JPEG", quality=93)
    thumb_url = save_workflow_image(proj.id, slot.id, f"thumb_{hist_id}", make_thumbnail(out_img), fmt="JPEG", quality=85)

    val = validate_studio_image(out_img, marketplace=proj.marketplace, role=role_enum, category=proj.category)

    if slot.history and slot.history_index < len(slot.history) - 1:
        slot.history = slot.history[: slot.history_index + 1]
    slot.history.append(
        WorkflowEditEntry(
            id=hist_id,
            slot_id=slot.id,
            image_url=proc_url,
            operation=operation,
            prompt=slot.custom_instructions,
            created_at=utc_now(),
        )
    )
    slot.history_index = len(slot.history) - 1
    slot.processed_url = proc_url
    slot.thumbnail_url = thumb_url
    slot.validation_report = val.model_dump(mode="json")
    slot.status = SlotStatus.VALIDATION_FAILED if val.has_hard_failures else SlotStatus.EDITING
    slot.updated_at = utc_now()
    save_project(proj)

    return {"success": True, "slot": slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.post("/validate-image")
def validate_slot_image(req: SlotActionRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(req.project_id, req.slot_id, user_id)
    target = slot.processed_url or slot.original_url
    if not target:
        raise HTTPException(status_code=400, detail="No image in slot to validate.")
    img = _load_pil(target)
    try:
        role_enum = ImageRole(slot.role)
    except Exception:
        role_enum = ImageRole.ALTERNATE_ANGLE
    val = validate_studio_image(img, marketplace=proj.marketplace, role=role_enum, category=proj.category)
    slot.validation_report = val.model_dump(mode="json")
    if val.has_hard_failures:
        slot.status = SlotStatus.VALIDATION_FAILED
    slot.updated_at = utc_now()
    save_project(proj)
    return {"success": True, "validation_report": slot.validation_report, "slot": slot.model_dump(mode="json")}


def _slot_has_blocking_failure(slot: WorkflowSlot) -> bool:
    """Return True only if validation failed and was not intentionally overridden by seller."""
    if not (slot.validation_report and slot.validation_report.get("has_hard_failures")):
        return False
    checks = slot.validation_report.get("checks") or []
    empty_fail = any(
        c.get("name") == "Product Visibility" and c.get("is_hard_failure")
        for c in checks
    )
    latest_op = slot.history[slot.history_index].operation if (slot.history and 0 <= slot.history_index < len(slot.history)) else None
    has_user_override = bool(
        slot.edit_params.get("background_mode")
        or slot.edit_params.get("coverage") is not None
        or latest_op == "client_live_render"
        or slot.processed_url is None
    )
    return empty_fail or not has_user_override


@router.post("/save-rendered")
async def save_rendered_slot_image(
    project_id: str = Form(...),
    slot_id: str = Form(...),
    file: UploadFile = File(...),
    verified_facts: Optional[str] = Form(None),
    dimension_style: Optional[str] = Form(None),
    gift_collage_state: Optional[str] = Form(None),
    x_user_id: Optional[str] = Header(None),
):
    """Persist the exact live-preview composition rendered on the client canvas."""
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(project_id, slot_id, user_id)

    raw = await file.read()
    if not raw or len(raw) > MAX_SIZE:
        raise HTTPException(status_code=400, detail="Invalid or oversized rendered image.")
    try:
        out_img = Image.open(io.BytesIO(raw)).convert("RGB")
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"Could not decode rendered image: {exc}")

    if verified_facts:
        try:
            facts_dict = json.loads(verified_facts)
            if isinstance(facts_dict, dict):
                proj.verified_facts.update({k: v for k, v in facts_dict.items() if v is not None})
        except Exception:
            pass
    if dimension_style:
        try:
            ds_dict = json.loads(dimension_style)
            if isinstance(ds_dict, dict):
                slot.edit_params["dimension_style"] = ds_dict
        except Exception:
            pass
    if gift_collage_state:
        try:
            gc_dict = json.loads(gift_collage_state)
            if isinstance(gc_dict, dict):
                slot.edit_params["gift_collage_state"] = gc_dict
                if isinstance(gc_dict.get("items"), list):
                    slot.edit_params["included_items"] = gc_dict["items"]
        except Exception:
            pass

    try:
        role_enum = ImageRole(slot.role)
    except Exception:
        role_enum = ImageRole.ALTERNATE_ANGLE

    hist_id = new_id("hist")
    proc_url = save_workflow_image(proj.id, slot.id, f"proc_{hist_id}", out_img, fmt="JPEG", quality=95)
    thumb_url = save_workflow_image(proj.id, slot.id, f"thumb_{hist_id}", make_thumbnail(out_img), fmt="JPEG", quality=88)

    val = validate_studio_image(out_img, marketplace=proj.marketplace, role=role_enum, category=proj.category)
    if slot.history and slot.history_index < len(slot.history) - 1:
        slot.history = slot.history[: slot.history_index + 1]
    slot.history.append(
        WorkflowEditEntry(
            id=hist_id,
            slot_id=slot.id,
            image_url=proc_url,
            operation="client_live_render",
            prompt=slot.custom_instructions,
            created_at=utc_now(),
        )
    )
    slot.history_index = len(slot.history) - 1
    slot.processed_url = proc_url
    slot.thumbnail_url = thumb_url
    slot.validation_report = val.model_dump(mode="json")
    slot.status = SlotStatus.EDITING
    slot.updated_at = utc_now()
    save_project(proj)

    return {"success": True, "slot": slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.post("/approve-image")
def approve_slot_image(req: SlotActionRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(req.project_id, req.slot_id, user_id)
    if not (slot.processed_url or slot.original_url):
        raise HTTPException(status_code=400, detail="Capture an image before approving this slot.")
    # Seller explicitly confirmed/approved this image in the studio UI.
    slot.status = SlotStatus.APPROVED
    slot.updated_at = utc_now()
    save_project(proj)
    return {"success": True, "slot": slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.post("/reorder")
def reorder_slots(req: ReorderSlotsRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    by_id = {s.id: s for s in proj.slots}
    reordered: List[WorkflowSlot] = []
    for sid in req.ordered_slot_ids:
        if sid in by_id:
            reordered.append(by_id.pop(sid))
    reordered.extend(by_id.values())
    for idx, s in enumerate(reordered):
        s.sequence = idx
        s.updated_at = utc_now()
    proj.slots = reordered
    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/add-slot")
def add_workflow_slot(req: AddSlotRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    # Enforce one unique category entry per product (multi-image categories store items inside their slot).
    if any(s.role == req.role for s in proj.slots):
        return {"success": True, "already_exists": True, "project": proj.model_dump(mode="json")}
    spec = {
        "role": req.role,
        "title": req.title or req.role.replace("_", " ").title(),
        "required": req.required,
        "guidance": req.capture_instructions.model_dump(mode="json") if req.capture_instructions else {},
    }
    new_slot = _build_slot(proj.id, len(proj.slots), spec, proj.marketplace, proj.category)
    proj.slots.append(new_slot)
    save_project(proj)
    return {"success": True, "slot": new_slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.delete("/slot/{slot_id}")
def delete_workflow_slot(
    slot_id: str,
    project_id: str = Query(...),
    x_user_id: Optional[str] = Header(None),
):
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(project_id, slot_id, user_id)
    proj.slots = [s for s in proj.slots if s.id != slot.id]
    for idx, s in enumerate(proj.slots):
        s.sequence = idx
    save_project(proj)
    return {"success": True, "project": proj.model_dump(mode="json")}


@router.post("/update-slot")
def update_slot_metadata(req: UpdateSlotMetaRequest, x_user_id: Optional[str] = Header(None)):
    """Rename a slot, change its image type/role, or restore its suggested name."""
    user_id = _uid(x_user_id)
    proj, slot = _find_slot(req.project_id, req.slot_id, user_id)
    if req.restore_suggested:
        if slot.suggested_title:
            slot.title = slot.suggested_title
    elif req.title is not None and req.title.strip():
        if not slot.suggested_title:
            slot.suggested_title = slot.title
        slot.title = req.title.strip()
    if req.role is not None and req.role.strip():
        slot.role = req.role.strip()
        slot.marketplace_restrictions = get_slot_marketplace_restrictions(
            proj.marketplace, slot.role, proj.category
        )
    slot.updated_at = utc_now()
    save_project(proj)
    return {"success": True, "slot": slot.model_dump(mode="json"), "project": proj.model_dump(mode="json")}


@router.get("/ai-review/{project_id}")
@router.post("/ai-review/{project_id}")
def ai_review_project(project_id: str, x_user_id: Optional[str] = Header(None)):
    """Run AI Product Image Quality Assistant across all slots in a project."""
    user_id = _uid(x_user_id)
    try:
        proj = get_project(project_id, user_id=user_id)
    except PermissionError as pe:
        raise HTTPException(status_code=403, detail=str(pe))
    if not proj:
        raise HTTPException(status_code=404, detail="Workflow project not found.")
    return review_workflow_quality(proj)


@router.get("/projects")
def get_all_workflow_projects(x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    return {"success": True, "projects": [p.model_dump(mode="json") for p in list_projects(user_id=user_id)]}


@router.get("/project/{project_id}")
def get_workflow_project(project_id: str, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    try:
        proj = get_project(project_id, user_id=user_id)
    except PermissionError as pe:
        raise HTTPException(status_code=403, detail=str(pe))
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")
    return {
        "success": True,
        "project": proj.model_dump(mode="json"),
        "marketplace_rules": get_marketplace_summary(proj.marketplace, proj.category),
    }


@router.post("/complete")
def complete_workflow(req: CompleteWorkflowRequest, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj = get_project(req.project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")

    if req.save_as_draft:
        proj.status = "draft"
        save_project(proj)
        return {"success": True, "marketplace_ready": False, "project": proj.model_dump(mode="json")}

    unmet_required = [s.title for s in proj.slots if s.required and not (s.processed_url or s.original_url)]
    hard_failed = [
        s.title
        for s in proj.slots
        if s.status != SlotStatus.APPROVED and _slot_has_blocking_failure(s)
    ]
    if not req.force_continue and (unmet_required or hard_failed):
        raise HTTPException(
            status_code=409,
            detail={
                "message": "Mandatory slots or compliance checks require attention before completing gallery.",
                "unmet_required": unmet_required,
                "hard_failed": hard_failed,
            },
        )

    proj.status = "completed"
    save_project(proj)
    return {
        "success": True,
        "marketplace_ready": not (unmet_required or hard_failed),
        "project": proj.model_dump(mode="json"),
    }


@router.get("/export/{project_id}")
def export_workflow_zip(project_id: str, x_user_id: Optional[str] = Header(None)):
    user_id = _uid(x_user_id)
    proj = get_project(project_id, user_id=user_id)
    if not proj:
        raise HTTPException(status_code=404, detail="Project not found.")

    captured = [s for s in sorted(proj.slots, key=lambda x: x.sequence) if (s.processed_url or s.original_url)]
    if not captured:
        raise HTTPException(status_code=400, detail="No captured images to export.")

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for idx, slot in enumerate(captured, start=1):
            img = _load_pil(slot.processed_url or slot.original_url or "")
            img_buf = io.BytesIO()
            img.save(img_buf, format="JPEG", quality=94)
            slug = slot.role.replace("-", "_")
            zf.writestr(f"Hastkala_Image_Workflow/{idx:02d}_{slug}.jpg", img_buf.getvalue())
        zf.writestr(
            "Hastkala_Image_Workflow/workflow_summary.json",
            json.dumps(proj.model_dump(mode="json"), indent=2),
        )
    buf.seek(0)
    return StreamingResponse(
        buf,
        media_type="application/zip",
        headers={"Content-Disposition": f'attachment; filename="Hastkala_Image_Workflow_{proj.id}.zip"'},
    )
