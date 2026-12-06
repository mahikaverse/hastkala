"""Role-specific image generation & editing engine for HastKala Product Studio."""

from __future__ import annotations

import logging
from typing import Any, Dict, Optional

import cv2
import numpy as np
from PIL import Image, ImageEnhance, ImageFilter

from app.api.ai import (
    _fetch_ai_scene_background,
    _render_editorial_scene_backdrop,
    harmonize_scene_pil,
)
from app.product_studio.background_removal import (
    extract_product_cutout,
    frame_main_image_for_marketplace,
)
from app.product_studio.infographic import (
    render_dimensions_infographic,
    render_list_infographic,
)
from app.product_studio.marketplace_presets import get_marketplace_preset
from app.product_studio.prompts import build_lifestyle_scene_prompt
from app.product_studio.schemas import ImageRole, VerifiedProductFacts

logger = logging.getLogger("hastkala.product_studio.generator")


def _apply_crop_box(img: Image.Image, crop_box: Optional[Dict[str, float]]) -> Image.Image:
    if not crop_box:
        return img
    w, h = img.size
    x = max(0, min(w - 1, int(round(float(crop_box.get("x", 0.0)) * w))))
    y = max(0, min(h - 1, int(round(float(crop_box.get("y", 0.0)) * h))))
    cw = max(1, min(w - x, int(round(float(crop_box.get("w", 1.0)) * w))))
    ch = max(1, min(h - y, int(round(float(crop_box.get("h", 1.0)) * h))))
    return img.crop((x, y, x + cw, y + ch))


def _enhance_real_photo(
    img: Image.Image,
    detail_mode: bool = False,
    brightness: float = 1.04,
    contrast: float = 1.08,
    sharpness: float = 1.18,
    canvas_size: int = 1200,
    crop_box: Optional[Dict[str, float]] = None,
) -> Image.Image:
    """
    Enhance actual uploaded interior/detail/alternate photos without inventing features:
    - Mild shadow lift (CLAHE on luminance L-channel) for interior compartments
    - Controlled sharpening for craftsmanship/texture details
    - Square-canvas framing preserving original proportions
    """
    working = _apply_crop_box(img.convert("RGB"), crop_box)
    arr = np.array(working, dtype=np.uint8)
    lab = cv2.cvtColor(arr, cv2.COLOR_RGB2LAB)
    l_chan, a_chan, b_chan = cv2.split(lab)
    clip = 1.8 if detail_mode else 2.2
    clahe = cv2.createCLAHE(clipLimit=clip, tileGridSize=(8, 8))
    l_enhanced = clahe.apply(l_chan)
    # Blend 35% CLAHE with 65% original luminance to preserve authentic colour/tone
    l_out = np.clip(0.65 * l_chan.astype(np.float32) + 0.35 * l_enhanced.astype(np.float32), 0, 255).astype(np.uint8)
    merged = cv2.cvtColor(cv2.merge([l_out, a_chan, b_chan]), cv2.COLOR_LAB2RGB)
    out = Image.fromarray(merged, mode="RGB")

    if abs(brightness - 1.0) > 1e-2:
        out = ImageEnhance.Brightness(out).enhance(brightness)
    if abs(contrast - 1.0) > 1e-2:
        out = ImageEnhance.Contrast(out).enhance(contrast)
    if abs(sharpness - 1.0) > 1e-2:
        out = ImageEnhance.Sharpness(out).enhance(sharpness)
    if detail_mode:
        out = out.filter(ImageFilter.UnsharpMask(radius=1.2, percent=110, threshold=3))

    # Fit cleanly inside square marketplace canvas without distorting aspect ratio
    out_dim = max(1000, canvas_size)
    scale = min(out_dim / max(1, out.width), out_dim / max(1, out.height))
    dw = max(1, int(round(out.width * scale)))
    dh = max(1, int(round(out.height * scale)))
    resized = out.resize((dw, dh), Image.LANCZOS)
    canvas = Image.new("RGB", (out_dim, out_dim), (248, 248, 248))
    canvas.paste(resized, ((out_dim - dw) // 2, (out_dim - dh) // 2))
    return canvas


def generate_image_for_role(
    original_img: Image.Image,
    role: ImageRole,
    marketplace: str,
    category: str,
    facts: VerifiedProductFacts,
    custom_instructions: str = "",
    edit_params: Optional[Dict[str, Any]] = None,
    color_desc: str = "natural artisan",
    seed: int = 42,
) -> tuple[Image.Image, str]:
    """
    Generate or process a studio image according to its assigned role and marketplace preset.
    Returns (PIL RGB Image, operation description).
    """
    params = edit_params or {}
    preset = get_marketplace_preset(marketplace, category)
    canvas_size = max(1000, min(1600, int(preset.get("recommended_resolution", 1200))))
    crop_box = params.get("crop_box")
    bg_mode = params.get("background_mode")

    if bg_mode == "original":
        return _enhance_real_photo(
            original_img,
            detail_mode=False,
            brightness=1.0,
            contrast=1.0,
            sharpness=1.0,
            canvas_size=canvas_size,
            crop_box=crop_box,
        ), "original_preserved"

    if role == ImageRole.MAIN_IMAGE or bg_mode == "pure_white":
        main_cfg = preset.get("main_image", {})
        cov = float(params.get("coverage") or main_cfg.get("min_coverage", 0.85))
        allow_shadow = bool(main_cfg.get("allow_shadow", False))
        shadow_int = float(params.get("shadow_intensity", 0.35 if allow_shadow else 0.0))
        cutout, _ = extract_product_cutout(original_img)
        result = frame_main_image_for_marketplace(
            cutout,
            target_coverage=cov,
            canvas_size=canvas_size,
            allow_shadow=allow_shadow,
            shadow_intensity=shadow_int,
            crop_box=crop_box,
        )
        return result, f"main_white_bg_cov_{int(round(cov * 100))}"

    if role == ImageRole.LIFESTYLE or bg_mode == "lifestyle_ai":
        cutout, _ = extract_product_cutout(_apply_crop_box(original_img, crop_box))
        prompt = build_lifestyle_scene_prompt(category, color_desc, custom_instructions)
        bg_img, provider = _fetch_ai_scene_background(
            prompt=prompt,
            style="terracotta_sandstone",
            seed=seed,
            size=1080,
        )
        result = harmonize_scene_pil(
            subject_rgba=cutout,
            bg_image=bg_img,
            output_size=1080,
            lighting_intensity=float(params.get("brightness", 1.0)),
            shadow_intensity=float(params.get("shadow_intensity", 0.65)),
        )
        return result, f"lifestyle_scene_{provider}"

    if bg_mode == "studio_warm":
        cutout, _ = extract_product_cutout(_apply_crop_box(original_img, crop_box))
        result = harmonize_scene_pil(
            subject_rgba=cutout,
            bg_top_hex="#F5F3F0",
            bg_bottom_hex="#E5DFD7",
            output_size=1080,
            lighting_intensity=float(params.get("brightness", 1.0)),
            shadow_intensity=float(params.get("shadow_intensity", 0.45)),
        )
        return result, "studio_warm_backdrop"

    if bg_mode in ("travertine_luxury", "marble_beauty", "linen_editorial", "terracotta_sandstone"):
        cutout, _ = extract_product_cutout(_apply_crop_box(original_img, crop_box))
        bg_img = _render_editorial_scene_backdrop(bg_mode, size=1080)
        result = harmonize_scene_pil(
            subject_rgba=cutout,
            bg_image=bg_img,
            output_size=1080,
            lighting_intensity=float(params.get("brightness", 1.0)),
            shadow_intensity=float(params.get("shadow_intensity", 0.65)),
        )
        return result, f"studio_template_{bg_mode}"

    if role == ImageRole.DIMENSIONS:
        cutout, _ = extract_product_cutout(_apply_crop_box(original_img, crop_box))
        result = render_dimensions_infographic(cutout, facts, canvas_size=canvas_size)
        return result, "dimensions_infographic"

    if role == ImageRole.PACKAGE_CONTENTS:
        items = facts.package_contents or facts.accessories_included
        cutout, _ = extract_product_cutout(_apply_crop_box(original_img, crop_box))
        result = render_list_infographic(
            cutout,
            title="What's in the Box",
            subtitle="Verified included items",
            items=items,
            canvas_size=canvas_size,
        )
        return result, "package_contents_infographic"

    if role == ImageRole.USAGE_INSTRUCTIONS:
        cutout, _ = extract_product_cutout(_apply_crop_box(original_img, crop_box))
        result = render_list_infographic(
            cutout,
            title="Care & Usage Guide",
            subtitle="Verified instructions",
            items=facts.usage_instructions,
            canvas_size=canvas_size,
        )
        return result, "usage_instructions_infographic"

    if role == ImageRole.PRODUCT_BENEFITS:
        cutout, _ = extract_product_cutout(_apply_crop_box(original_img, crop_box))
        result = render_list_infographic(
            cutout,
            title="Key Craft Highlights",
            subtitle="Verified product details",
            items=facts.product_benefits or ([facts.material_details] if facts.material_details else []),
            canvas_size=canvas_size,
        )
        return result, "product_benefits_infographic"

    # interior_view, product_details, alternate_angle -> real photo enhancement
    is_detail = role == ImageRole.PRODUCT_DETAILS
    result = _enhance_real_photo(
        original_img,
        detail_mode=is_detail,
        brightness=float(params.get("brightness", 1.06 if role == ImageRole.INTERIOR_VIEW else 1.02)),
        contrast=float(params.get("contrast", 1.08)),
        sharpness=float(params.get("sharpness", 1.24 if is_detail else 1.12)),
        canvas_size=canvas_size,
        crop_box=crop_box,
    )
    return result, f"real_enhance_{role.value}"
