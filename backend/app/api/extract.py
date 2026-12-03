import logging
from typing import Any, Dict

from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel

from app.ai.catalog_extractor import (
    extract_consolidated_product_details,
    extract_product_details,
    extract_step1_product_details,
    extract_step2_quantity_details,
    extract_step3_story_details,
)
from app.ai.token_tracker import get_usage_summary, reset_usage
from app.schemas.catalog import ExtractionResponse, TranscriptRequest

logger = logging.getLogger("hastkala.ai.extract")

router = APIRouter(prefix="/api/ai", tags=["AI"])


class StepExtractionResponse(BaseModel):
    success: bool
    data: Dict[str, Any]
    error: str = None


@router.post("/extract-product-details", response_model=ExtractionResponse)
async def extract_details(req: TranscriptRequest):
    """Extract complete product catalog details."""
    logger.info(f"Full extract request: {len(req.transcript)} chars")
    try:
        data = extract_product_details(req.transcript)
        return ExtractionResponse(success=True, data=data)
    except Exception as e:
        logger.error(f"Extraction error: {e}")
        raise HTTPException(status_code=500, detail=f"Extraction failed: {e}")


@router.post("/extract-step1", response_model=StepExtractionResponse)
async def extract_step1(request: Request):
    """Step 1: Extract product name, category, material, craft, color, size, weight.

    Accepts either JSON {"transcript": "..."} or multipart form with a
    "transcript" field plus an optional "image" file (product photo), so the
    form can be completed from speech alone, or from speech + photo.
    """
    transcript = ""
    product_type = None
    category = None
    image_bytes = None
    image_mime = None

    content_type = request.headers.get("content-type", "")
    if content_type.startswith("multipart/form-data"):
        form = await request.form()
        transcript = str(form.get("transcript") or "").strip()
        product_type = (form.get("product_type") or None)
        category = (form.get("category") or None)
        if product_type is not None:
            product_type = str(product_type).strip() or None
        if category is not None:
            category = str(category).strip() or None
        image = form.get("image")
        if image is not None and hasattr(image, "read"):
            image_bytes = await image.read()
            image_mime = getattr(image, "content_type", None) or "image/jpeg"
            if not image_bytes:
                image_bytes = None
    else:
        try:
            body = await request.json()
            transcript = str(body.get("transcript") or "").strip()
            product_type = body.get("product_type")
            category = body.get("category")
        except Exception:
            transcript = ""

    logger.info(
        f"Extract Step 1 request: {len(transcript)} chars, "
        f"product_type={product_type}, category={category}, "
        f"image={'yes' if image_bytes else 'no'}"
    )
    if not transcript and not image_bytes:
        return StepExtractionResponse(
            success=False, data={}, error="No transcript or image provided"
        )

    try:
        data = extract_step1_product_details(
            transcript,
            image_bytes=image_bytes,
            image_mime=image_mime,
            product_type=product_type,
            category=category,
        )
        return StepExtractionResponse(success=True, data=data)
    except Exception as e:
        logger.error(f"Step 1 extraction error: {e}")
        return StepExtractionResponse(success=False, data={}, error=str(e))


@router.post("/extract-step2", response_model=StepExtractionResponse)
async def extract_step2(req: TranscriptRequest):
    """Step 2: Extract quantity, capacity, making time, making process (or MOQ/restocking for Ready-made)."""
    logger.info(f"Extract Step 2 request: {len(req.transcript)} chars, product_type={req.product_type}")
    try:
        data = extract_step2_quantity_details(req.transcript, product_type=req.product_type)
        return StepExtractionResponse(success=True, data=data)
    except Exception as e:
        logger.error(f"Step 2 extraction error: {e}")
        return StepExtractionResponse(success=False, data={}, error=str(e))


@router.post("/extract-step3", response_model=StepExtractionResponse)
async def extract_step3(req: TranscriptRequest):
    """Step 3: Extract craft origin story, location, artisan heritage (or product/brand description for Ready-made)."""
    logger.info(f"Extract Step 3 request: {len(req.transcript)} chars, product_type={req.product_type}")
    try:
        data = extract_step3_story_details(req.transcript, product_type=req.product_type)
        return StepExtractionResponse(success=True, data=data)
    except Exception as e:
        logger.error(f"Step 3 extraction error: {e}")
        return StepExtractionResponse(success=False, data={}, error=str(e))


@router.post("/extract-consolidated", response_model=StepExtractionResponse)
async def extract_consolidated(request: Request):
    """Consolidated single-call extraction for Step 1 + Step 2 + Step 3."""
    transcript = ""
    product_type = None
    category = None
    image_bytes = None
    image_mime = None

    content_type = request.headers.get("content-type", "")
    if content_type.startswith("multipart/form-data"):
        form = await request.form()
        transcript = str(form.get("transcript") or "").strip()
        product_type = str(form.get("product_type") or "").strip() or None
        category = str(form.get("category") or "").strip() or None
        image = form.get("image")
        if image is not None and hasattr(image, "read"):
            image_bytes = await image.read()
            image_mime = getattr(image, "content_type", None) or "image/jpeg"
            if not image_bytes:
                image_bytes = None
    else:
        try:
            body = await request.json()
            transcript = str(body.get("transcript") or "").strip()
            product_type = body.get("product_type")
            category = body.get("category")
        except Exception:
            transcript = ""

    if not transcript and not image_bytes:
        return StepExtractionResponse(
            success=False, data={}, error="No transcript or image provided"
        )
    try:
        data = extract_consolidated_product_details(
            transcript,
            image_bytes=image_bytes,
            image_mime=image_mime,
            product_type=product_type,
            category=category,
        )
        return StepExtractionResponse(success=True, data=data)
    except Exception as e:
        logger.error(f"Consolidated extraction error: {e}")
        return StepExtractionResponse(success=False, data={}, error=str(e))


@router.get("/token-usage")
async def token_usage_endpoint():
    """Return per-feature Groq LLM token usage (excludes Deepgram STT)."""
    return {"success": True, **get_usage_summary()}


@router.post("/token-usage/reset")
async def token_usage_reset_endpoint():
    reset_usage()
    return {"success": True}
