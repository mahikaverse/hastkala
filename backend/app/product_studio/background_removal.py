"""Main-image segmentation, centering, proportional framing, and white-canvas engine."""

from __future__ import annotations

import logging
from typing import Tuple

import cv2
import numpy as np
from PIL import Image

from app.api.ai import remove_background_from_pil, validate_cutout_alpha

logger = logging.getLogger("hastkala.product_studio.bg")


def extract_product_cutout(img: Image.Image) -> Tuple[Image.Image, dict]:
    """
    Remove background using the existing rembg / BiRefNet + topology-aware hole pipeline
    without altering original product pixels.
    """
    rgba = remove_background_from_pil(img)
    if rgba.mode != "RGBA":
        rgba = rgba.convert("RGBA")
    alpha = np.array(rgba.split()[3], dtype=np.uint8)
    validation = validate_cutout_alpha(alpha)
    return rgba, validation


def _tight_alpha_crop(rgba: Image.Image, alpha_threshold: int = 12) -> Image.Image:
    """Crop tightly to non-transparent pixels using alpha mask (never clips bright product edges)."""
    arr = np.array(rgba.convert("RGBA"), dtype=np.uint8)
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > alpha_threshold)
    if len(ys) == 0:
        return rgba.convert("RGBA")
    y1, y2 = int(ys.min()), int(ys.max()) + 1
    x1, x2 = int(xs.min()), int(xs.max()) + 1
    return Image.fromarray(arr[y1:y2, x1:x2], mode="RGBA")


def frame_main_image_for_marketplace(
    cutout_rgba: Image.Image,
    target_coverage: float = 0.85,
    canvas_size: int = 1200,
    allow_shadow: bool = False,
    shadow_intensity: float = 0.0,
    crop_box: dict | None = None,
    bg_rgb: tuple[int, int, int] = (255, 255, 255),
    offset_x: float = 0.0,
    offset_y: float = 0.0,
) -> Image.Image:
    """
    Place the extracted original product onto a pure white (#FFFFFF) square canvas:
    - Preserves original product pixels and accurate aspect ratio.
    - Centers the product horizontally and vertically.
    - Scales proportionally so the longest side satisfies marketplace coverage (e.g. 85%).
    - Adds optional subtle ground shadow only where marketplace permits.
    - Zero promotional text, borders, or decorative elements.
    """
    working = cutout_rgba.convert("RGBA")

    if crop_box:
        w, h = working.size
        x = max(0, min(w - 1, int(round(float(crop_box.get("x", 0.0)) * w))))
        y = max(0, min(h - 1, int(round(float(crop_box.get("y", 0.0)) * h))))
        cw = max(1, min(w - x, int(round(float(crop_box.get("w", 1.0)) * w))))
        ch = max(1, min(h - y, int(round(float(crop_box.get("h", 1.0)) * h))))
        working = working.crop((x, y, x + cw, y + ch))

    cropped = _tight_alpha_crop(working)
    pw, ph = cropped.size
    cov = max(0.55, min(0.94, float(target_coverage)))
    out_dim = max(1000, int(canvas_size))

    target_max = out_dim * cov
    scale = min(target_max / max(1, pw), target_max / max(1, ph))
    draw_w = max(1, int(round(pw * scale)))
    draw_h = max(1, int(round(ph * scale)))
    resized = cropped.resize((draw_w, draw_h), Image.LANCZOS)

    paste_x = int(round((out_dim - draw_w) // 2 + offset_x * out_dim))
    paste_y = int(round((out_dim - draw_h) // 2 + offset_y * out_dim))

    canvas = Image.new("RGB", (out_dim, out_dim), bg_rgb)

    if allow_shadow and shadow_intensity > 0.01:
        si = max(0.0, min(1.0, float(shadow_intensity)))
        shadow_layer = np.zeros((out_dim, out_dim), dtype=np.float32)
        sy = min(out_dim - 10, paste_y + draw_h - max(2, int(draw_h * 0.02)))
        rx = max(12, int(draw_w * 0.42))
        ry = max(6, int(draw_h * 0.045))
        cx = max(10, min(out_dim - 10, paste_x + draw_w // 2))
        cv2.ellipse(shadow_layer, (cx, sy), (rx, ry), 0, 0, 360, 1.0, -1)
        shadow_layer = cv2.GaussianBlur(shadow_layer, (45, 21), 0)
        bg_arr = np.empty((out_dim, out_dim, 3), dtype=np.float32)
        bg_arr[:, :, 0] = bg_rgb[0]
        bg_arr[:, :, 1] = bg_rgb[1]
        bg_arr[:, :, 2] = bg_rgb[2]
        bg_arr -= shadow_layer[:, :, None] * (28.0 * si)
        canvas = Image.fromarray(np.clip(bg_arr, 0, 255).astype(np.uint8), mode="RGB")

    canvas.paste(resized, (paste_x, paste_y), resized.split()[3])
    return canvas
