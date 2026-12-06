"""OpenCV + Pillow image quality inspection (blur, sharpness, exposure, cropping, resolution)."""

from __future__ import annotations

from typing import Any, Dict, List

import cv2
import numpy as np
from PIL import Image

from app.product_image_workflow.schemas import QualityReport


DEFAULT_QUALITY_THRESHOLDS: Dict[str, Any] = {
    "min_width": 600,
    "min_height": 600,
    "min_blur_var": 35.0,
    "min_sharpness": 12.0,
    "min_brightness": 42.0,
    "max_brightness": 235.0,
    "max_underexposed_ratio": 0.45,
    "max_overexposed_ratio": 0.40,
    "min_coverage": 0.12,
}


def get_category_quality_thresholds(category: str, role: str) -> Dict[str, Any]:
    t = dict(DEFAULT_QUALITY_THRESHOLDS)
    low = (category or "").lower()
    if "jewel" in low:
        t["min_coverage"] = 0.08
    if role == "product_details":
        t["min_blur_var"] = 40.0
    return t


def inspect_image_quality(
    img: Image.Image,
    category: str = "",
    role: str = "main_image",
) -> QualityReport:
    """
    Inspect captured/uploaded photo immediately using OpenCV & Pillow.
    Avoids false rejection by adapting thresholds to category & role while blocking
    severely blurry, pitch-dark, clipped, or low-resolution photos.
    """
    thresholds = get_category_quality_thresholds(category, role)
    rgb = np.array(img.convert("RGB"), dtype=np.uint8)
    h, w = rgb.shape[:2]
    gray = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY)

    # 1. Blur & sharpness
    blur_var = float(cv2.Laplacian(gray, cv2.CV_64F).var())
    gx = cv2.Sobel(gray, cv2.CV_64F, 1, 0, ksize=3)
    gy = cv2.Sobel(gray, cv2.CV_64F, 0, 1, ksize=3)
    sharpness = float(np.mean(np.sqrt(gx * gx + gy * gy)))

    # 2. Brightness & exposure clipping
    brightness = float(gray.mean())
    underexposed = float((gray < 25).mean())
    overexposed = float((gray > 248).mean())

    # 3. Foreground visibility / framing / edge cropping via edge + contrast saliency
    blurred = cv2.GaussianBlur(gray, (5, 5), 0)
    edges = cv2.Canny(blurred, 35, 110)
    kernel = np.ones((9, 9), np.uint8)
    salient = cv2.dilate(edges, kernel, iterations=2)
    ys, xs = np.where(salient > 0)

    if len(ys) > 0:
        bbox_w = int(xs.max() - xs.min() + 1)
        bbox_h = int(ys.max() - ys.min() + 1)
        est_coverage = max(bbox_w / max(1, w), bbox_h / max(1, h))
        border_hits = (
            (edges[0, :] > 0).mean()
            + (edges[-1, :] > 0).mean()
            + (edges[:, 0] > 0).mean()
            + (edges[:, -1] > 0).mean()
        ) / 4.0
        edge_cropped = bool(border_hits > 0.18 and role == "main_image")
    else:
        est_coverage = 0.0
        edge_cropped = False

    issues: List[str] = []
    recs: List[str] = []

    if max(w, h) < thresholds["min_width"]:
        issues.append("Image resolution is insufficient. Capture closer or use higher camera resolution.")
    if blur_var < thresholds["min_blur_var"] and sharpness < thresholds["min_sharpness"]:
        issues.append("Image is blurry. Hold steady and capture again.")
    elif blur_var < thresholds["min_blur_var"] * 1.3:
        recs.append("Image is slightly soft; steady lighting will make details sharper.")

    if brightness < thresholds["min_brightness"] or underexposed > thresholds["max_underexposed_ratio"]:
        issues.append("Product is too dark. Improve lighting and capture again.")
    elif brightness > thresholds["max_brightness"] or overexposed > thresholds["max_overexposed_ratio"]:
        issues.append("Image is overexposed. Reduce direct glare or flash.")

    if est_coverage < thresholds["min_coverage"]:
        issues.append("Product is too small or not clearly visible in the frame. Move closer.")
    if edge_cropped:
        recs.append("Product edge may be touching the frame border; leave a small margin.")

    return QualityReport(
        passed=len(issues) == 0,
        blur_score=round(blur_var, 2),
        sharpness_score=round(sharpness, 2),
        brightness=round(brightness, 2),
        underexposed_ratio=round(underexposed, 3),
        overexposed_ratio=round(overexposed, 3),
        width=w,
        height=h,
        estimated_coverage=round(est_coverage, 3),
        edge_cropped=edge_cropped,
        issues=issues,
        recommendations=recs,
    )
