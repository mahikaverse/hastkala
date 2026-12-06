"""Multi-image AI vision analysis using Groq Vision with safe visual-only fallbacks."""

from __future__ import annotations

import base64
import io
import json
import logging
from typing import List

from PIL import Image

from app.api.ai import detect_product_category
from app.core.config import settings
from app.product_studio.prompts import VISION_ANALYSIS_SYSTEM_PROMPT
from app.product_studio.schemas import ImageRole, ProductAnalysisResult

logger = logging.getLogger("hastkala.product_studio.vision")

_VALID_ROLES = {r.value for r in ImageRole}


def _encode_thumb_b64(img: Image.Image, max_dim: int = 512) -> str:
    copy = img.convert("RGB")
    copy.thumbnail((max_dim, max_dim), Image.LANCZOS)
    buf = io.BytesIO()
    copy.save(buf, format="JPEG", quality=82)
    return base64.b64encode(buf.getvalue()).decode("utf-8")


def _fallback_analysis(images: List[Image.Image]) -> ProductAnalysisResult:
    """Deterministic local fallback when Vision LLM is unavailable."""
    det = detect_product_category(images[0]) if images else {"detected_category": "handicrafts"}
    cat = det.get("detected_category", "handicrafts")
    default_roles = [
        "main_image",
        "interior_view",
        "product_details",
        "lifestyle",
        "dimensions",
        "package_contents",
        "alternate_angle",
    ]
    classifications = []
    for i in range(len(images)):
        role = default_roles[i] if i < len(default_roles) else "alternate_angle"
        classifications.append({
            "index": i,
            "suggested_role": role,
            "confidence": 0.65 if i == 0 else 0.5,
            "detected_angle": "front" if i == 0 else "alternate",
            "reason": "Assigned by upload order (vision fallback)",
            "role_mismatch_note": "",
        })
    return ProductAnalysisResult(
        category=cat,
        product_name_suggestion=f"Handcrafted {cat.replace('_', ' ').title()}",
        main_colour="Natural / Artisan finish",
        material="Not visually confirmed",
        shape_and_design="Handcrafted structure",
        visible_craftsmanship=[],
        product_features=[],
        visible_accessories=[],
        packaging_information="Not visually confirmed",
        available_angles=["front" if images else "none"],
        missing_photographs=["Interior view", "Close-up detail shot", "Package contents"],
        missing_user_inputs=[
            "Actual product dimensions",
            "Product weight",
            "Package contents",
            "Material details",
            "Usage instructions",
        ],
        image_classifications=classifications,
    )


def analyze_product_images(images: List[Image.Image]) -> ProductAnalysisResult:
    """
    Analyze 1..10 uploaded product photographs with Groq Vision.
    Distinguishes visually verified facts from user-provided specs and suggests per-image roles.
    """
    if not images:
        return _fallback_analysis([])

    if not settings.GROQ_API_KEY:
        logger.info("[VISION] GROQ_API_KEY missing; using local fallback analysis")
        return _fallback_analysis(images)

    try:
        from groq import Groq

        client = Groq(api_key=settings.GROQ_API_KEY)
        content: list[dict] = [
            {
                "type": "text",
                "text": (
                    f"Analyse these {len(images)} product photograph(s) (indexed 0 to {len(images) - 1}). "
                    "Only report what is visually verified. Suggest the best role for each index."
                ),
            }
        ]
        for idx, img in enumerate(images[:10]):
            b64 = _encode_thumb_b64(img)
            content.append({
                "type": "image_url",
                "image_url": {"url": f"data:image/jpeg;base64,{b64}"},
            })

        vision_models = [
            "meta-llama/llama-4-scout-17b-16e-instruct",
            "llama-3.2-90b-vision-preview",
            "llama-3.2-11b-vision-preview",
        ]
        raw_text = ""
        for model_name in vision_models:
            try:
                resp = client.chat.completions.create(
                    model=model_name,
                    temperature=0.2,
                    max_tokens=900,
                    response_format={"type": "json_object"},
                    messages=[
                        {"role": "system", "content": VISION_ANALYSIS_SYSTEM_PROMPT},
                        {"role": "user", "content": content},
                    ],
                )
                raw_text = (resp.choices[0].message.content or "").strip()
                if raw_text:
                    break
            except Exception as me:
                logger.warning(f"[VISION] Model {model_name} failed: {me}")
                continue

        if not raw_text:
            return _fallback_analysis(images)

        parsed = json.loads(raw_text)
        classifications = parsed.get("image_classifications") or []
        norm_cls = []
        seen_idx = set()
        for item in classifications:
            idx = int(item.get("index", len(norm_cls)))
            if idx in seen_idx or idx < 0 or idx >= len(images):
                continue
            seen_idx.add(idx)
            role = str(item.get("suggested_role", "alternate_angle"))
            if role not in _VALID_ROLES:
                role = "alternate_angle"
            norm_cls.append({
                "index": idx,
                "suggested_role": role,
                "confidence": float(item.get("confidence", 0.75)),
                "detected_angle": str(item.get("detected_angle", "")),
                "reason": str(item.get("reason", "")),
                "role_mismatch_note": str(item.get("role_mismatch_note", "")),
            })

        for i in range(len(images)):
            if i not in seen_idx:
                norm_cls.append({
                    "index": i,
                    "suggested_role": "main_image" if i == 0 else "alternate_angle",
                    "confidence": 0.5,
                    "detected_angle": "",
                    "reason": "Additional uploaded angle",
                    "role_mismatch_note": "",
                })
        norm_cls.sort(key=lambda x: x["index"])

        return ProductAnalysisResult(
            category=str(parsed.get("category") or "handicrafts"),
            product_name_suggestion=str(parsed.get("product_name_suggestion") or "Handcrafted Product"),
            main_colour=str(parsed.get("main_colour") or ""),
            material=str(parsed.get("material") or "Not visually confirmed"),
            shape_and_design=str(parsed.get("shape_and_design") or ""),
            visible_craftsmanship=[str(x) for x in (parsed.get("visible_craftsmanship") or [])],
            product_features=[str(x) for x in (parsed.get("product_features") or [])],
            visible_accessories=[str(x) for x in (parsed.get("visible_accessories") or [])],
            packaging_information=str(parsed.get("packaging_information") or ""),
            available_angles=[str(x) for x in (parsed.get("available_angles") or [])],
            missing_photographs=[str(x) for x in (parsed.get("missing_photographs") or [])],
            missing_user_inputs=[str(x) for x in (parsed.get("missing_user_inputs") or [])],
            image_classifications=norm_cls,
        )
    except Exception as e:
        logger.warning(f"[VISION] Analysis failed, using fallback: {e}")
        return _fallback_analysis(images)
