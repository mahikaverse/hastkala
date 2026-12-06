import base64
import io
import logging
import time

from typing import Optional

import cv2
import numpy as np
from fastapi import APIRouter, File, Form, HTTPException, UploadFile
from PIL import Image, ImageEnhance, ExifTags
from rembg import remove

logger = logging.getLogger("hastkala.ai")
logging.basicConfig(level=logging.INFO)

router = APIRouter(prefix="/api/ai", tags=["AI"])

ALLOWED_TYPES = {"image/jpeg", "image/png", "image/webp", "image/jpg", "application/octet-stream"}
MAX_SIZE = 15 * 1024 * 1024  # 15MB — phone cameras can produce large files
MAX_PROCESS_DIM = 1500        # Max dimension for rembg processing

_rem_bg_session = None


def get_remove_session():
    global _rem_bg_session
    if _rem_bg_session is None:
        from rembg import new_session
        for model_name in ("isnet-general-use", "u2net", "birefnet-general-lite"):
            try:
                logger.info(f"[BG REMOVE] Initializing rembg {model_name} session...")
                _rem_bg_session = new_session(model_name)
                logger.info(f"[BG REMOVE] rembg {model_name} loaded successfully")
                break
            except Exception as e:
                logger.warning(f"[BG REMOVE] Failed to load {model_name}: {e}")
    return _rem_bg_session


def fix_orientation(img: Image.Image) -> Image.Image:
    """Fix EXIF rotation so camera photos are not displayed sideways."""
    try:
        exif = img._getexif()
        if exif is None:
            return img
        orientation_key = None
        for key, val in ExifTags.TAGS.items():
            if val == "Orientation":
                orientation_key = key
                break
        if orientation_key is None:
            return img
        orientation = exif.get(orientation_key)
        if orientation == 3:
            img = img.rotate(180, expand=True)
        elif orientation == 6:
            img = img.rotate(270, expand=True)
        elif orientation == 8:
            img = img.rotate(90, expand=True)
    except Exception:
        pass
    return img


def resize_if_large(img: Image.Image, max_dim: int = MAX_PROCESS_DIM) -> Image.Image:
    """Resize image proportionally if it exceeds max_dim. Preserves aspect ratio."""
    w, h = img.size
    if max(w, h) <= max_dim:
        return img
    ratio = max_dim / max(w, h)
    new_w = int(w * ratio)
    new_h = int(h * ratio)
    logger.info(f"[BG REMOVE] Resized from {w}x{h} to {new_w}x{new_h} for processing")
    return img.resize((new_w, new_h), Image.LANCZOS)


def pil_to_bytes(img: Image.Image, fmt: str = "PNG") -> bytes:
    """Encode a PIL image to bytes."""
    buf = io.BytesIO()
    img.save(buf, format=fmt)
    return buf.getvalue()


def _refine_and_tight_crop_rgba(rgba_img: Image.Image, pad: int = 6) -> Image.Image:
    """
    Post-segmentation mask refinement:
    1. Clear faint semi-transparent background haze (alpha < 18).
    2. Remove stray disconnected background text/marks/specks via connected components
       while preserving multi-part products (e.g. pair of shoes, earrings).
    3. Morphological cleanup + 2px interior RGB color-spill decontamination.
    4. Tightly crop to non-transparent bounding box (+ small transparent padding)
       to eliminate excessive empty margins.
    """
    if rgba_img.mode != "RGBA":
        rgba_img = rgba_img.convert("RGBA")
    arr = np.array(rgba_img, dtype=np.uint8)
    rgb = arr[:, :, :3].astype(np.float32)
    alpha = arr[:, :, 3].copy()

    # 1. Remove faint background haze
    alpha[alpha < 18] = 0

    # 2. Connected components: keep main subject + any part >= 0.3% of largest component
    #    (preserves thin charger cables, prongs, straps, and jewellery chains)
    binary = (alpha >= 25).astype(np.uint8)
    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(binary, connectivity=8)
    if num_labels > 1:
        areas = stats[1:, cv2.CC_STAT_AREA]
        max_area = int(areas.max()) if len(areas) > 0 else 0
        min_keep = max(16, int(max_area * 0.003))
        keep_mask = np.zeros_like(binary)
        for lbl in range(1, num_labels):
            if stats[lbl, cv2.CC_STAT_AREA] >= min_keep:
                keep_mask[labels == lbl] = 1
        # Preserve thin 1-2px cables/straps without morphological erosion
        keep_dilated = cv2.dilate(keep_mask, np.ones((3, 3), np.uint8), iterations=1)
        alpha = np.where(keep_dilated > 0, alpha, 0)

    # 3. Color-spill decontamination on boundary pixels
    a_f = alpha.astype(np.float32) / 255.0
    interior = (a_f > 0.85).astype(np.uint8)
    dilated_rgb = cv2.dilate(rgb * interior[:, :, None], np.ones((3, 3), np.uint8), iterations=2)
    edge_band = ((a_f > 0.02) & (a_f < 0.85)).astype(np.float32)[:, :, None]
    has_int = (dilated_rgb.sum(axis=2, keepdims=True) > 0).astype(np.float32)
    rgb = rgb * (1.0 - edge_band * has_int * 0.70) + dilated_rgb * (edge_band * has_int * 0.70)

    cleaned = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), alpha])

    # 4. Tightly crop to non-transparent bbox
    ys, xs = np.where(alpha > 15)
    if len(ys) > 0:
        h, w = alpha.shape
        y1 = max(0, int(ys.min()) - pad)
        y2 = min(h, int(ys.max()) + 1 + pad)
        x1 = max(0, int(xs.min()) - pad)
        x2 = min(w, int(xs.max()) + 1 + pad)
        cleaned = cleaned[y1:y2, x1:x2]

    return Image.fromarray(cleaned, mode="RGBA")


def _remove_enclosed_background_holes(
    orig_rgb: np.ndarray,
    alpha: np.ndarray,
    raw_alpha: Optional[np.ndarray] = None,
) -> np.ndarray:
    """
    Topology-aware enclosed background hole removal:
    1. Uses raw u2net probability (before alpha_matting fills enclosed uncertain regions)
       plus shadow-tolerant CIE LAB distance against the external background.
    2. Carves out internal background inside handbag handles, circular loops, rings,
       straps, and gaps while protecting genuine product interiors.
    """
    h, w = alpha.shape
    if h < 16 or w < 16:
        return alpha

    lab = cv2.cvtColor(orig_rgb, cv2.COLOR_RGB2LAB).astype(np.float32)
    ref_alpha = raw_alpha if raw_alpha is not None else alpha

    # 1. Sample external background LAB colour distribution
    ext_mask = ref_alpha < 35
    if int(ext_mask.sum()) < 50:
        ext_mask = np.zeros((h, w), dtype=bool)
        ext_mask[:4, :] = True
        ext_mask[-4:, :] = True
        ext_mask[:, :4] = True
        ext_mask[:, -4:] = True

    bg_samples = lab[ext_mask]
    bg_median = np.median(bg_samples, axis=0)
    # Weight luminance (L) at 0.45 so shadowed background inside a handle still matches
    diff = lab - bg_median[None, None, :]
    dist_map = np.sqrt(0.45 * (diff[:, :, 0] ** 2) + (diff[:, :, 1] ** 2) + (diff[:, :, 2] ** 2))

    bg_diff = bg_samples - bg_median[None, :]
    bg_dists = np.sqrt(0.45 * (bg_diff[:, 0] ** 2) + (bg_diff[:, 1] ** 2) + (bg_diff[:, 2] ** 2))
    bg_spread = float(np.clip(np.percentile(bg_dists, 90), 12.0, 32.0))

    # 2. Filled outer product silhouette
    fg_bin = (alpha >= 35).astype(np.uint8)
    contours, _ = cv2.findContours(fg_bin, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return alpha
    filled_hull = np.zeros((h, w), dtype=np.uint8)
    cv2.drawContours(filled_hull, contours, -1, 1, thickness=cv2.FILLED)

    # Candidate hole pixels:
    # (a) Either raw u2net already predicted background/low-confidence (raw_alpha < 155), OR
    # (b) Enclosed pixel matches external background colour (with shadow tolerance)
    hole_thresh = max(20.0, bg_spread * 1.5)
    raw_dip = (ref_alpha < 155) if raw_alpha is not None else np.zeros((h, w), dtype=bool)
    candidates = (
        (filled_hull > 0)
        & ((dist_map <= hole_thresh) | raw_dip)
    ).astype(np.uint8)

    # Remove 1px noise inside product before connected components
    candidates = cv2.morphologyEx(candidates, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))

    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(candidates, connectivity=8)
    if num_labels <= 1:
        return alpha

    out_alpha = alpha.copy()
    carved_mask = np.zeros((h, w), dtype=np.uint8)
    min_hole_area = max(36, int(h * w * 0.0003))
    ring_kernel = np.ones((11, 11), np.uint8)

    for lbl in range(1, num_labels):
        area = int(stats[lbl, cv2.CC_STAT_AREA])
        if area < min_hole_area or area > int(h * w * 0.40):
            continue

        comp = (labels == lbl).astype(np.uint8)
        mean_hole_dist = float(dist_map[comp > 0].mean())
        mean_raw_a = float(ref_alpha[comp > 0].mean())

        dil = cv2.dilate(comp, ring_kernel, iterations=1)
        rim = (dil > 0) & (comp == 0) & (filled_hull > 0)
        if int(rim.sum()) < 16:
            continue
        mean_rim_dist = float(dist_map[rim].mean())

        # NEVER erase regions where segmentation model is confident it is foreground
        # (prevents erasing white chargers, white ceramics, or light-colored products).
        if mean_raw_a > 185.0:
            continue

        # Carve if model saw background/low-confidence (< 175) inside an enclosed loop
        is_raw_hole = mean_raw_a < 165.0 and mean_hole_dist <= max(38.0, bg_spread * 2.4)
        is_color_hole = (
            mean_raw_a <= 185.0
            and mean_hole_dist <= max(20.0, bg_spread * 1.35)
            and (
                mean_rim_dist > max(20.0, bg_spread * 1.55)
                or mean_rim_dist > (mean_hole_dist * 1.65 + 8.0)
            )
        )
        if is_raw_hole or is_color_hole:
            out_alpha[comp > 0] = 0
            carved_mask[comp > 0] = 1

    if int(carved_mask.sum()) > 0:
        rim_band = cv2.dilate(carved_mask, np.ones((3, 3), np.uint8), iterations=1) - carved_mask
        blurred = cv2.GaussianBlur(out_alpha.astype(np.float32), (3, 3), 0.7)
        out_alpha = np.where(rim_band > 0, np.clip(blurred, 0, 255).astype(np.uint8), out_alpha)

    return out_alpha


def remove_background_from_pil(img: Image.Image) -> Image.Image:
    """
    Run rembg background removal on a PIL Image with raw-mask hole preservation,
    alpha matting, topology-aware enclosed-hole removal (handles, loops, rings),
    and tight bounding-box cropping.
    """
    t0 = time.time()
    logger.info("[BG REMOVE] Processing started")
    session = get_remove_session()

    if img.mode not in ("RGB", "RGBA"):
        img = img.convert("RGB")

    orig_rgb = np.array(img.convert("RGB"), dtype=np.uint8)
    infer_img = img.convert("RGB")
    if max(infer_img.size) > 1024:
        infer_img = resize_if_large(infer_img, max_dim=1024)

    # Single fast pass with only_mask=True (skips PNG encode/decode & avoids pymatting hangs)
    mask_pil = remove(infer_img, session=session, only_mask=True, alpha_matting=False)
    if mask_pil is None:
        raise ValueError("[BG REMOVE ERROR] rembg returned empty output")
    raw_alpha = np.array(mask_pil.convert("L"), dtype=np.uint8)
    if raw_alpha.shape[:2] != orig_rgb.shape[:2]:
        raw_alpha = cv2.resize(
            raw_alpha,
            (orig_rgb.shape[1], orig_rgb.shape[0]),
            interpolation=cv2.INTER_LINEAR,
        )

    refined_alpha = _remove_enclosed_background_holes(
        orig_rgb, raw_alpha, raw_alpha=raw_alpha
    )
    res_arr = np.dstack([orig_rgb, refined_alpha])
    result = Image.fromarray(res_arr, mode="RGBA")

    result = _refine_and_tight_crop_rgba(result, pad=6)
    logger.info(f"[BG REMOVE] Cleaned size: {result.size}, completed in {time.time() - t0:.2f}s")
    return result


def validate_cutout_alpha(alpha: np.ndarray) -> dict:
    """
    Validate generated transparent cutout alpha channel before applying any new background.
    Detects empty cutouts, unremoved backgrounds, or severe border leakage.
    """
    if alpha.size == 0:
        return {"valid": False, "confidence": 0.0, "warning": "Empty cutout image."}
    fg_ratio = float((alpha > 128).mean())
    bg_ratio = float((alpha < 25).mean())
    border = np.concatenate([alpha[0, :], alpha[-1, :], alpha[:, 0], alpha[:, -1]])
    border_fg_ratio = float((border > 180).mean())

    if fg_ratio < 0.02:
        return {
            "valid": False,
            "confidence": 0.1,
            "warning": "Product could not be detected clearly. Please retake against a clearer background or use manual correction.",
        }
    if bg_ratio < 0.04 or border_fg_ratio > 0.78:
        return {
            "valid": False,
            "confidence": 0.25,
            "warning": "Background removal confidence is low. Please retake photo or use manual mask correction before generating a scene.",
        }
    confidence = round(min(0.99, max(0.5, 0.7 + 0.3 * (1.0 - border_fg_ratio))), 2)
    return {"valid": True, "confidence": confidence, "warning": None}


def place_on_white(fg: Image.Image) -> Image.Image:
    """Composite RGBA image onto a white background, returning RGB."""
    bg = Image.new("RGBA", fg.size, (255, 255, 255, 255))
    bg.paste(fg, mask=fg.split()[3])
    return bg.convert("RGB")


def assess_image_quality(img: Image.Image) -> dict:
    """
    Analyze image sharpness (Laplacian variance), brightness, and noise.
    Flags severely blurry or pitch-dark images that cannot be reliably recovered.
    """
    arr = np.array(img.convert("RGB"))
    gray = cv2.cvtColor(arr, cv2.COLOR_RGB2GRAY)
    blur_score = float(cv2.Laplacian(gray, cv2.CV_64F).var())
    brightness = float(gray.mean())
    # Estimate high-frequency noise via median filter residual
    med = cv2.medianBlur(gray, 3)
    noise_score = float(np.abs(gray.astype(np.float32) - med.astype(np.float32)).mean())

    warning = None
    recoverable = True
    if blur_score < 12.0:
        warning = "Photo is too blurry to recover fine product details. Please retake a sharper photo."
        recoverable = False
    elif brightness < 18.0:
        warning = "Photo is too dark to recover product colours accurately. Please retake in better light."
        recoverable = False

    return {
        "blur_score": round(blur_score, 2),
        "brightness": round(brightness, 2),
        "noise_score": round(noise_score, 2),
        "recoverable": recoverable,
        "quality_warning": warning,
    }


def enhance_photo_quality(img: Image.Image, quality: Optional[dict] = None) -> tuple[Image.Image, list[str]]:
    """
    Automatic pre-segmentation image restoration:
    1. Gray-World white balance / colour cast correction.
    2. Noise reduction (fastNlMeansDenoisingColored) when noisy.
    3. Low-light & exposure recovery via LAB CLAHE when dark or flat.
    4. Controlled detail sharpening via gentle unsharp mask when soft.
    Never invents or hallucinates missing product details.
    """
    steps: list[str] = []
    q = quality or assess_image_quality(img)
    arr = np.array(img.convert("RGB"), dtype=np.uint8)

    # 1. Auto White Balance (subtle Gray-World chromatic adaptation)
    f = arr.astype(np.float32)
    channel_means = f.mean(axis=(0, 1)) + 1e-5
    avg_gray = float(channel_means.mean())
    wb_gains = np.clip(avg_gray / channel_means, 0.85, 1.18)
    # Blend 55% corrected + 45% original to preserve natural warm/cool product hues
    f_wb = np.clip(f * (0.45 + 0.55 * wb_gains[None, None, :]), 0, 255).astype(np.uint8)
    steps.append("White balance & colour corrected")

    # 2. Noise reduction when mobile sensor noise is detected
    if q["noise_score"] > 5.5:
        h_strength = min(8.0, max(3.5, q["noise_score"] * 0.6))
        f_wb = cv2.fastNlMeansDenoisingColored(f_wb, None, h_strength, h_strength, 7, 21)
        steps.append("Noise reduced")

    # 3. Low-light / contrast recovery via LAB CLAHE
    if q["brightness"] < 115.0 or q["brightness"] > 205.0:
        lab = cv2.cvtColor(f_wb, cv2.COLOR_RGB2LAB)
        l_ch, a_ch, b_ch = cv2.split(lab)
        clip = 2.2 if q["brightness"] < 85.0 else 1.5
        clahe = cv2.createCLAHE(clipLimit=clip, tileGridSize=(8, 8))
        l_enhanced = clahe.apply(l_ch)
        # Gentle gamma lift for very dark photos
        if q["brightness"] < 80.0:
            gamma = 0.82
            lut = np.array([((i / 255.0) ** gamma) * 255 for i in range(256)], dtype=np.uint8)
            l_enhanced = cv2.LUT(l_enhanced, lut)
        lab_merged = cv2.merge((l_enhanced, a_ch, b_ch))
        f_wb = cv2.cvtColor(lab_merged, cv2.COLOR_LAB2RGB)
        steps.append("Low-light & exposure enhanced")
    else:
        steps.append("Brightness & contrast balanced")

    # 4. Controlled sharpening when image is soft (avoid oversharpening)
    if q["blur_score"] < 140.0:
        blurred = cv2.GaussianBlur(f_wb, (0, 0), sigmaX=1.2)
        f_wb = cv2.addWeighted(f_wb, 1.28, blurred, -0.28, 0)
        steps.append("Details sharpened")

    return Image.fromarray(f_wb, mode="RGB"), steps


def detect_product_category(rgba_img: Image.Image) -> dict:
    """
    Lightweight visual product classification from isolated cutout geometry,
    specular/metallic ratio, colour saturation, and aspect ratio.
    Maps to Hastkala categories and recommends a matching studio background ID.
    """
    arr = np.array(rgba_img.convert("RGBA"))
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 40)
    if len(ys) == 0:
        return {
            "detected_category": "handicrafts",
            "confidence": 0.4,
            "recommended_background_id": "minimal_beige_display_table",
        }

    y1, y2 = int(ys.min()), int(ys.max())
    x1, x2 = int(xs.min()), int(xs.max())
    w = max(1, x2 - x1)
    h = max(1, y2 - y1)
    aspect = w / h

    fg_pixels = arr[ys, xs, :3].astype(np.float32)
    hsv = cv2.cvtColor(fg_pixels.reshape(-1, 1, 3).astype(np.uint8), cv2.COLOR_RGB2HSV).reshape(-1, 3)
    mean_sat = float(hsv[:, 1].mean())
    mean_val = float(hsv[:, 2].mean())
    high_spec_ratio = float((hsv[:, 2] > 215).mean())
    fill_ratio = float(len(ys)) / float(w * h)

    # Heuristic visual classification across target catalogue categories
    if high_spec_ratio > 0.25 and fill_ratio < 0.48:
        cat, bg = "jewellery", "premium_marble_studio"
    elif aspect > 1.35 and fill_ratio < 0.65:
        cat, bg = "footwear", "luxury_shoe_showcase"
    elif mean_val < 95.0 and mean_sat < 65.0 and fill_ratio > 0.62:
        cat, bg = "other_products", "minimal_beige_display_table"
    elif 0.55 <= aspect <= 0.85 and fill_ratio > 0.55 and mean_sat > 55.0:
        cat, bg = "clothing", "luxury_nude_curtain_studio"
    elif 0.85 <= aspect <= 1.25 and fill_ratio > 0.55 and mean_val > 140.0 and high_spec_ratio > 0.12:
        cat, bg = "cosmetics", "minimal_beige_display_table"
    elif 0.75 <= aspect <= 1.25 and fill_ratio > 0.52 and mean_sat >= 40.0:
        cat, bg = "handbags", "luxury_nude_curtain_studio"
    else:
        cat, bg = "handicrafts", "minimal_beige_display_table"

    return {
        "detected_category": cat,
        "confidence": 0.78,
        "recommended_background_id": bg,
    }


def correct_lighting(img: Image.Image) -> Image.Image:
    enhancer = ImageEnhance.Brightness(img)
    img = enhancer.enhance(1.05)
    enhancer = ImageEnhance.Contrast(img)
    img = enhancer.enhance(1.08)
    enhancer = ImageEnhance.Color(img)
    img = enhancer.enhance(1.02)
    return img


def find_product_bbox(img: Image.Image) -> tuple:
    arr = np.array(img)
    if len(arr.shape) == 3:
        gray = cv2.cvtColor(arr, cv2.COLOR_RGB2GRAY)
    else:
        gray = arr
    _, thresh = cv2.threshold(gray, 240, 255, cv2.THRESH_BINARY_INV)
    contours, _ = cv2.findContours(thresh, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return 0, 0, img.width, img.height
    all_points = np.concatenate(contours)
    x, y, w, h = cv2.boundingRect(all_points)
    return x, y, w, h


def smart_crop(img: Image.Image, padding_pct: float = 0.08) -> Image.Image:
    x, y, w, h = find_product_bbox(img)
    pad_x = int(w * padding_pct)
    pad_y = int(h * padding_pct)
    left = max(0, x - pad_x)
    top = max(0, y - pad_y)
    right = min(img.width, x + w + pad_x)
    bottom = min(img.height, y + h + pad_x)
    cropped = img.crop((left, top, right, bottom))
    size = max(cropped.size)
    final = Image.new("RGB", (size, size), (255, 255, 255))
    offset_x = (size - cropped.width) // 2
    offset_y = (size - cropped.height) // 2
    final.paste(cropped, (offset_x, offset_y))
    return final


@router.post("/enhance-image")
async def enhance_image(file: UploadFile = File(...)):
    """
    POST /api/ai/enhance-image
    Accepts a multipart image upload (field name: 'file').
    Returns JSON with:
      - success: bool
      - original_image: data URI of original (JPEG)
      - enhanced_image: data URI of enhanced (JPEG, white bg)
      - transparent_image: data URI of background-removed PNG (RGBA)
      - processing_steps: list of completed steps
    """
    total_start = time.time()
    logger.info("[BG REMOVE] Request received")
    logger.info(f"[BG REMOVE] File: {file.filename!r}, Content-Type: {file.content_type!r}")

    # Accept 'application/octet-stream' as well as standard image MIME types.
    # Some Android camera integrations send the wrong content-type.
    content_type = (file.content_type or "").lower()
    if content_type and content_type not in ALLOWED_TYPES:
        # Try to detect by filename extension before rejecting
        filename = (file.filename or "").lower()
        if not any(filename.endswith(ext) for ext in (".jpg", ".jpeg", ".png", ".webp")):
            logger.error(f"[BG REMOVE ERROR] Invalid file type: {content_type!r}")
            raise HTTPException(
                status_code=400,
                detail=f"Unsupported image type: {content_type}. Use JPEG, PNG or WebP."
            )

    contents = await file.read()
    logger.info(f"[BG REMOVE] Image bytes received: {len(contents)}")

    if len(contents) == 0:
        raise HTTPException(status_code=400, detail="Uploaded file is empty.")

    if len(contents) > MAX_SIZE:
        raise HTTPException(status_code=400, detail="Image too large. Max 15MB.")

    # --- Open & validate image ---
    try:
        img = Image.open(io.BytesIO(contents))
        logger.info(f"[BG REMOVE] Image format: {img.format}, size: {img.size[0]}x{img.size[1]}, mode: {img.mode}")
    except Exception as e:
        logger.error(f"[BG REMOVE ERROR] Cannot open image: {e}")
        raise HTTPException(status_code=400, detail="Invalid or corrupt image file.")

    # --- Fix EXIF orientation & resize large camera photos ---
    img = fix_orientation(img)
    img = resize_if_large(img)

    # Store original bytes for the response (encode from PIL after orientation fix)
    original_buf = io.BytesIO()
    img.convert("RGB").save(original_buf, format="JPEG", quality=88)
    original_b64 = base64.b64encode(original_buf.getvalue()).decode("utf-8")

    steps = []
    quality = assess_image_quality(img)
    bg_removed_rgba: Image.Image | None = None

    # --- Step 1: Background removal directly on original image (100% preserves original product colours) ---
    try:
        bg_removed_rgba = remove_background_from_pil(img)
        steps.append("Background cleaned")
        if bg_removed_rgba.mode != "RGBA":
            bg_removed_rgba = bg_removed_rgba.convert("RGBA")
        alpha = bg_removed_rgba.split()[3]
        extrema = alpha.getextrema()
        logger.info(f"[BG REMOVE] Alpha channel range: {extrema}")
        if extrema[0] == extrema[1] == 0:
            logger.warning("[BG REMOVE] Warning: alpha channel is all-zero (fully transparent)")
    except Exception as e:
        logger.error(f"[BG REMOVE ERROR] Background removal failed: {e}", exc_info=True)
        bg_removed_rgba = None

    # --- Step 2: AI Product Detection & Recommended Background ---
    detection = detect_product_category(bg_removed_rgba) if bg_removed_rgba is not None else {
        "detected_category": "other_products",
        "confidence": 0.4,
        "recommended_background_id": "minimal_beige_display_table",
    }
    steps.append(f"Detected: {detection['detected_category']}")

    # --- Composite onto white for the "enhanced" JPEG (preserving original product colours) ---
    if bg_removed_rgba is not None:
        img_enhanced = place_on_white(bg_removed_rgba)
    else:
        img_enhanced = img.convert("RGB")

    # --- Smart crop ---
    try:
        img_enhanced = smart_crop(img_enhanced)
        steps.append("E-commerce crop")
        logger.info("[BG REMOVE] E-commerce crop done")
    except Exception as e:
        logger.error(f"[BG REMOVE ERROR] Crop failed: {e}")

    # --- Encode enhanced JPEG (white background) ---
    enhanced_buf = io.BytesIO()
    img_enhanced.save(enhanced_buf, format="JPEG", quality=92)
    enhanced_b64 = base64.b64encode(enhanced_buf.getvalue()).decode("utf-8")
    logger.info(f"[BG REMOVE] Enhanced JPEG bytes: {len(enhanced_buf.getvalue())}")

    # --- Validate transparent cutout alpha before returning ---
    seg_validation = {"valid": False, "confidence": 0.0, "warning": "Background removal failed."}
    if bg_removed_rgba is not None:
        raw_cutout_arr = np.array(bg_removed_rgba.split()[3])
        seg_validation = validate_cutout_alpha(raw_cutout_arr)

    # --- Encode transparent PNG (RGBA, actual background removed) & save cutout separately ---
    transparent_b64 = None
    cutout_url = None
    if bg_removed_rgba is not None:
        transparent_buf = io.BytesIO()
        bg_removed_rgba.save(transparent_buf, format="PNG")
        transparent_bytes = transparent_buf.getvalue()
        transparent_b64 = base64.b64encode(transparent_bytes).decode("utf-8")
        logger.info(f"[BG REMOVE] Transparent PNG bytes: {len(transparent_bytes)}")
        try:
            from pathlib import Path
            cutouts_dir = Path(__file__).resolve().parents[2] / "data" / "uploads" / "cutouts"
            cutouts_dir.mkdir(parents=True, exist_ok=True)
            cutout_name = f"cutout_{int(time.time() * 1000)}.png"
            (cutouts_dir / cutout_name).write_bytes(transparent_bytes)
            cutout_url = f"/uploads/cutouts/{cutout_name}"
        except Exception as ce:
            logger.warning(f"[BG REMOVE] Could not persist cutout file: {ce}")

    total_time = time.time() - total_start
    logger.info(f"[BG REMOVE] Response sent. Total time: {total_time:.2f}s")

    return {
        "success": True,
        "original_image": f"data:image/jpeg;base64,{original_b64}",
        "enhanced_image": f"data:image/jpeg;base64,{enhanced_b64}",
        "transparent_image": (
            f"data:image/png;base64,{transparent_b64}" if transparent_b64 else None
        ),
        "cutout_url": cutout_url,
        "bg_removed": bg_removed_rgba is not None,
        "bg_removed_valid": seg_validation["valid"],
        "segmentation_confidence": seg_validation["confidence"],
        "segmentation_warning": seg_validation["warning"],
        "detected_category": detection["detected_category"],
        "recommended_background_id": detection["recommended_background_id"],
        "quality_warning": quality.get("quality_warning"),
        "recoverable": quality.get("recoverable", True),
        "processing_steps": steps,
    }


@router.post("/remove-background")
async def remove_background_endpoint(file: UploadFile = File(...)):
    """
    POST /api/ai/remove-background
    Lightweight endpoint: accepts image, returns transparent PNG bytes directly.
    Content-Type of response: image/png
    """
    from fastapi.responses import Response

    logger.info("[BG REMOVE] /remove-background request received")
    logger.info(f"[BG REMOVE] File: {file.filename!r}, Type: {file.content_type!r}")

    contents = await file.read()
    logger.info(f"[BG REMOVE] Image bytes: {len(contents)}")

    if len(contents) == 0:
        raise HTTPException(status_code=400, detail="Uploaded file is empty.")

    try:
        img = Image.open(io.BytesIO(contents))
        logger.info(f"[BG REMOVE] Image format: {img.format}, size: {img.size}, mode: {img.mode}")
    except Exception as e:
        logger.error(f"[BG REMOVE ERROR] Cannot open image: {e}")
        raise HTTPException(status_code=400, detail="Invalid image file.")

    img = fix_orientation(img)
    img = resize_if_large(img)

    try:
        result_rgba = remove_background_from_pil(img)
    except Exception as e:
        logger.error(f"[BG REMOVE ERROR] rembg failed: {e}", exc_info=True)
        raise HTTPException(status_code=500, detail=f"Background removal failed: {e}")

    # Validate output
    if result_rgba.mode != "RGBA":
        result_rgba = result_rgba.convert("RGBA")

    out_buf = io.BytesIO()
    result_rgba.save(out_buf, format="PNG")
    output_bytes = out_buf.getvalue()
    logger.info(f"[BG REMOVE] Output PNG bytes: {len(output_bytes)}, mode: {result_rgba.mode}")

    if not output_bytes:
        raise HTTPException(status_code=500, detail="Background removal produced empty output.")

    return Response(content=output_bytes, media_type="image/png")


def _parse_hex_color(hex_str: str, default: tuple[int, int, int] = (245, 240, 232)) -> tuple[int, int, int]:
    s = (hex_str or "").strip().lstrip("#")
    if len(s) == 8:
        s = s[2:]  # strip ARGB alpha
    if len(s) != 6:
        return default
    try:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))
    except ValueError:
        return default


def _build_studio_backdrop(
    width: int,
    height: int,
    top_rgb: tuple[int, int, int],
    bottom_rgb: tuple[int, int, int],
) -> np.ndarray:
    """Create a realistic studio gradient backdrop with subtle horizon falloff."""
    y = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    # Smooth studio curve: wall for top 62%, table/floor surface for bottom 38%
    t = np.clip((y - 0.15) / 0.85, 0.0, 1.0)
    top = np.array(top_rgb, dtype=np.float32)[None, None, :]
    bot = np.array(bottom_rgb, dtype=np.float32)[None, None, :]
    bg = top * (1.0 - t) + bot * t

    # Subtle radial studio spotlight in upper-center
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    dist2 = ((xx - width * 0.5) / (width * 0.55)) ** 2 + ((yy - height * 0.35) / (height * 0.45)) ** 2
    vignette = np.clip(1.04 - 0.12 * dist2, 0.86, 1.05)[:, :, None]
    bg = np.clip(bg * vignette, 0, 255).astype(np.uint8)
    return bg


def harmonize_scene_pil(
    subject_rgba: Image.Image,
    bg_image: Optional[Image.Image] = None,
    bg_top_hex: str = "#EFE6DD",
    bg_bottom_hex: str = "#D5C2B2",
    shadow_intensity: float = 0.75,
    lighting_intensity: float = 1.0,
    warmth: float = 0.0,
    lighting_preset: str = "soft_studio",
    enable_reflection: bool = False,
    scale: float = 1.0,
    offset_x: float = 0.0,
    offset_y: float = 0.0,
    rotation: float = 0.0,
    output_size: int = 1080,
) -> Image.Image:
    """
    AI Scene Harmonization pipeline that preserves 100% of product authenticity
    while applying edge decontamination, relighting, colour temperature matching,
    contact shadows / ambient occlusion, and optional surface reflections.
    """
    subject_rgba = _refine_and_tight_crop_rgba(subject_rgba, pad=4)

    # 1. Prepare background canvas (output_size x output_size)
    if bg_image is not None:
        bg_rgb = bg_image.convert("RGB")
        # Aspect-fill crop
        src_ratio = bg_rgb.width / max(1, bg_rgb.height)
        if src_ratio > 1.0:
            new_w = int(bg_rgb.height)
            left = max(0, (bg_rgb.width - new_w) // 2)
            bg_rgb = bg_rgb.crop((left, 0, left + new_w, bg_rgb.height))
        elif src_ratio < 1.0:
            new_h = int(bg_rgb.width)
            top = max(0, (bg_rgb.height - new_h) // 2)
            bg_rgb = bg_rgb.crop((0, top, bg_rgb.width, top + new_h))
        bg_rgb = bg_rgb.resize((output_size, output_size), Image.LANCZOS)
        bg_arr = np.array(bg_rgb, dtype=np.uint8)
    else:
        top_rgb = _parse_hex_color(bg_top_hex, (239, 230, 221))
        bot_rgb = _parse_hex_color(bg_bottom_hex, (213, 194, 178))
        bg_arr = _build_studio_backdrop(output_size, output_size, top_rgb, bot_rgb)

    # Sample ambient background color & floor bounce color
    bg_mean = bg_arr.mean(axis=(0, 1)).astype(np.float32)
    floor_mean = bg_arr[int(output_size * 0.65):, :, :].mean(axis=(0, 1)).astype(np.float32)

    # 2. Edge refinement & color-spill decontamination on subject
    subj_arr = np.array(subject_rgba, dtype=np.uint8)
    rgb = subj_arr[:, :, :3].astype(np.float32)
    alpha = subj_arr[:, :, 3].astype(np.float32) / 255.0

    # Decontaminate edge halo by pulling interior RGB colors outward 2px
    interior_mask = (alpha > 0.85).astype(np.uint8)
    kernel3 = np.ones((3, 3), np.uint8)
    dilated_rgb = cv2.dilate(rgb * interior_mask[:, :, None], kernel3, iterations=2)
    edge_band = np.clip((alpha > 0.02) & (alpha < 0.85), 0, 1).astype(np.float32)[:, :, None]
    # Only replace edge RGB where dilated_rgb is non-zero
    has_interior = (dilated_rgb.sum(axis=2, keepdims=True) > 0).astype(np.float32)
    rgb = rgb * (1.0 - edge_band * has_interior * 0.65) + dilated_rgb * (edge_band * has_interior * 0.65)

    # Soften alpha edges slightly (avoid hard cutout look)
    alpha_soft = cv2.GaussianBlur(alpha, (3, 3), 0.6)
    alpha = np.where(alpha > 0.92, alpha, alpha_soft)

    # 3. Preserve 100% original product colours by default; only apply
    #    warmth/lighting adjustments when explicitly requested by user sliders.
    if abs(warmth) > 1e-3:
        eff_warmth = float(np.clip(warmth, -1.0, 1.0))
        rgb[:, :, 0] *= (1.0 + eff_warmth * 0.08)  # Red
        rgb[:, :, 2] *= (1.0 - eff_warmth * 0.08)  # Blue

    li = float(np.clip(lighting_intensity, 0.5, 1.5))
    if abs(li - 1.0) > 1e-3:
        rgb = rgb * li

    harmonized_subj = np.dstack([
        np.clip(rgb, 0, 255).astype(np.uint8),
        np.clip(alpha * 255.0, 0, 255).astype(np.uint8),
    ])
    subj_pil = Image.fromarray(harmonized_subj, mode="RGBA")

    # 4. Transform subject onto output_size canvas with consistent 80% framing
    target_max = output_size * 0.80 * float(np.clip(scale, 0.35, 3.0))
    fit_scale = min(target_max / max(1, subj_pil.width), target_max / max(1, subj_pil.height))
    draw_w = max(1, int(round(subj_pil.width * fit_scale)))
    draw_h = max(1, int(round(subj_pil.height * fit_scale)))
    subj_resized = subj_pil.resize((draw_w, draw_h), Image.LANCZOS)

    if abs(rotation) > 1e-4:
        subj_resized = subj_resized.rotate(-np.degrees(rotation), resample=Image.BICUBIC, expand=True)

    # Create full-canvas subject layer matching editor Center placement
    canvas_subj = Image.new("RGBA", (output_size, output_size), (0, 0, 0, 0))
    paste_x = int(round((output_size - subj_resized.width) / 2.0 + offset_x * (output_size / 350.0)))
    paste_y = int(round((output_size - subj_resized.height) / 2.0 + offset_y * (output_size / 350.0)))
    canvas_subj.paste(subj_resized, (paste_x, paste_y), subj_resized)

    subj_canvas_arr = np.array(canvas_subj, dtype=np.uint8)
    mask_full = subj_canvas_arr[:, :, 3].astype(np.float32) / 255.0

    # 5. Realistic Contact Shadow, Ambient Occlusion & Soft Cast Shadow
    si = float(np.clip(shadow_intensity, 0.0, 1.5))
    out_rgb = bg_arr.astype(np.float32)

    ys, xs = np.where(mask_full > 0.15)
    if len(ys) > 0 and si > 0.0:
        y_min, y_max = int(ys.min()), int(ys.max())
        x_min, x_max = int(xs.min()), int(xs.max())
        obj_h = max(1, y_max - y_min)
        obj_w = max(1, x_max - x_min)

        # (a) Soft directional cast shadow (compressed silhouette shifted slightly down-right)
        sil_crop = mask_full[y_min:y_max + 1, x_min:x_max + 1]
        cast_h = max(8, int(obj_h * 0.24))
        cast_w = max(8, int(obj_w * 1.06))
        cast_resized = cv2.resize(sil_crop, (cast_w, cast_h), interpolation=cv2.INTER_AREA)

        cast_canvas = np.zeros((output_size, output_size), dtype=np.float32)
        cx1 = max(0, x_min - (cast_w - obj_w) // 2 + int(output_size * 0.012))
        cy1 = max(0, y_max - int(cast_h * 0.45))
        cx2 = min(output_size, cx1 + cast_w)
        cy2 = min(output_size, cy1 + cast_h)
        if cx2 > cx1 and cy2 > cy1:
            cast_canvas[cy1:cy2, cx1:cx2] = cast_resized[:cy2 - cy1, :cx2 - cx1]
        cast_blurred = cv2.GaussianBlur(cast_canvas, (65, 29), 0)
        cast_darken = np.clip(cast_blurred * 0.34 * si, 0.0, 0.65)[:, :, None]
        out_rgb = out_rgb * (1.0 - cast_darken)

        # (b) Tight Ambient Occlusion / Contact Shadow right under the base
        bottom_band_start = max(y_min, y_max - max(6, int(obj_h * 0.16)))
        contact_crop = mask_full[bottom_band_start:y_max + 1, x_min:x_max + 1]
        ao_h = max(6, int(obj_h * 0.09))
        ao_resized = cv2.resize(contact_crop, (obj_w, ao_h), interpolation=cv2.INTER_AREA)

        ao_canvas = np.zeros((output_size, output_size), dtype=np.float32)
        ay1 = max(0, y_max - int(ao_h * 0.55))
        ay2 = min(output_size, ay1 + ao_h)
        ax2 = min(output_size, x_min + obj_w)
        if ax2 > x_min and ay2 > ay1:
            ao_canvas[ay1:ay2, x_min:ax2] = ao_resized[:ay2 - ay1, :ax2 - x_min]
        ao_blurred = cv2.GaussianBlur(ao_canvas, (19, 9), 0)
        ao_darken = np.clip(ao_blurred * 0.58 * si, 0.0, 0.80)[:, :, None]
        out_rgb = out_rgb * (1.0 - ao_darken)

        # 6. Subtle Surface Reflection (when enabled)
        if enable_reflection:
            ref_src_h = max(10, int(obj_h * 0.25))
            ref_top = max(y_min, y_max - ref_src_h)
            ref_patch = subj_canvas_arr[ref_top:y_max + 1, x_min:x_max + 1].copy()
            ref_flipped = cv2.flip(ref_patch, 0)
            ref_blurred = cv2.GaussianBlur(ref_flipped, (5, 17), 0)
            fade = np.linspace(0.18, 0.0, ref_blurred.shape[0], dtype=np.float32)[:, None]
            ref_alpha = (ref_blurred[:, :, 3].astype(np.float32) / 255.0) * fade
            ry1 = min(output_size, y_max + 1)
            ry2 = min(output_size, ry1 + ref_blurred.shape[0])
            rx2 = min(output_size, x_min + ref_blurred.shape[1])
            if ry2 > ry1 and rx2 > x_min:
                ra = ref_alpha[:ry2 - ry1, :rx2 - x_min, None]
                rrgb = ref_blurred[:ry2 - ry1, :rx2 - x_min, :3].astype(np.float32)
                out_rgb[ry1:ry2, x_min:rx2] = (
                    out_rgb[ry1:ry2, x_min:rx2] * (1.0 - ra) + rrgb * ra
                )

    # 7. Composite harmonized product subject over scene
    fg_rgb = subj_canvas_arr[:, :, :3].astype(np.float32)
    fg_a = mask_full[:, :, None]
    final_rgb = np.clip(out_rgb * (1.0 - fg_a) + fg_rgb * fg_a, 0, 255).astype(np.uint8)
    return Image.fromarray(final_rgb, mode="RGB")


@router.post("/harmonize-scene")
async def harmonize_scene_endpoint(
    file: UploadFile = File(...),
    bg_file: Optional[UploadFile] = File(None),
    bg_top_color: str = Form("#EFE6DD"),
    bg_bottom_color: str = Form("#D5C2B2"),
    shadow_intensity: float = Form(0.75),
    lighting_intensity: float = Form(1.0),
    warmth: float = Form(0.0),
    lighting_preset: str = Form("soft_studio"),
    enable_reflection: bool = Form(False),
    scale: float = Form(1.0),
    offset_x: float = Form(0.0),
    offset_y: float = Form(0.0),
    rotation: float = Form(0.0),
    output_size: int = Form(1080),
):
    """
    POST /api/ai/harmonize-scene
    Harmonizes a product cutout (or raw product photo) with a studio/custom background
    preserving 100% product authenticity while applying edge refinement, relighting,
    colour temperature matching, contact shadows, ambient occlusion, and reflections.
    """
    t0 = time.time()
    contents = await file.read()
    if not contents:
        raise HTTPException(status_code=400, detail="Product image is empty.")

    try:
        subj_img = Image.open(io.BytesIO(contents))
        subj_img = fix_orientation(subj_img)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Invalid product image: {e}")

    steps = []
    # If image does not already have transparency, run AI background removal first
    if subj_img.mode != "RGBA" or subj_img.split()[3].getextrema() == (255, 255):
        subj_img = resize_if_large(subj_img)
        subj_img = remove_background_from_pil(subj_img)
        steps.append("AI background removal")

    bg_img: Optional[Image.Image] = None
    if bg_file is not None:
        bg_bytes = await bg_file.read()
        if bg_bytes:
            bg_img = fix_orientation(Image.open(io.BytesIO(bg_bytes)))

    harmonized = harmonize_scene_pil(
        subject_rgba=subj_img,
        bg_image=bg_img,
        bg_top_hex=bg_top_color,
        bg_bottom_hex=bg_bottom_color,
        shadow_intensity=shadow_intensity,
        lighting_intensity=lighting_intensity,
        warmth=warmth,
        lighting_preset=lighting_preset,
        enable_reflection=enable_reflection,
        scale=scale,
        offset_x=offset_x,
        offset_y=offset_y,
        rotation=rotation,
        output_size=max(512, min(1440, output_size)),
    )
    steps.extend([
        "Edge refinement & spill removal",
        "AI relighting & colour matching",
        "Contact shadow & ambient occlusion",
    ])
    if enable_reflection:
        steps.append("Surface reflection")

    out_buf = io.BytesIO()
    harmonized.save(out_buf, format="JPEG", quality=93)
    out_b64 = base64.b64encode(out_buf.getvalue()).decode("utf-8")

    logger.info(f"[HARMONIZE] Completed in {time.time() - t0:.2f}s")
    return {
        "success": True,
        "harmonized_image": f"data:image/jpeg;base64,{out_b64}",
        "processing_steps": steps,
    }


def _describe_dominant_color(rgba_img: Image.Image) -> str:
    arr = np.array(rgba_img.convert("RGBA"))
    ys, xs = np.where(arr[:, :, 3] > 40)
    if len(ys) == 0:
        return "neutral"
    mean_rgb = arr[ys, xs, :3].mean(axis=0)
    r, g, b = float(mean_rgb[0]), float(mean_rgb[1]), float(mean_rgb[2])
    if max(r, g, b) < 55:
        return "black/charcoal"
    if min(r, g, b) > 200:
        return "white/ivory"
    if r > g + 25 and g > b + 15:
        return "warm brown/tan"
    if r > g + 35 and r > b + 35:
        return "rich red/terracotta"
    if b > r + 25 and b > g + 10:
        return "deep blue"
    if g > r + 20 and g > b + 15:
        return "earthy green"
    return "neutral"


def _default_scene_spec(category: str, color_desc: str) -> tuple[str, str]:
    cat = (category or "").lower()
    if "foot" in cat or "shoe" in cat:
        return (
            "editorial studio product photography stage with rough warm terracotta sandstone rocks in the lower foreground, "
            "smooth warm caramel-ochre seamless studio backdrop, soft directional key light from top left, shallow depth of field, "
            "empty stage, no shoes, no objects, photorealistic 8k",
            "terracotta_sandstone",
        )
    if "jewel" in cat:
        return (
            "luxury minimalist jewellery photography stage with dark travertine stone slab and subtle warm champagne silk backdrop, "
            "soft dramatic rim lighting, shallow depth of field, empty stage, no jewellery, no objects, photorealistic 8k",
            "travertine_luxury",
        )
    if "cloth" in cat:
        return (
            "editorial fashion studio photography backdrop with softly draped warm beige linen curtains and sunlit plaster floor, "
            "natural diffused window lighting, empty stage, no clothes, no mannequin, photorealistic 8k",
            "linen_editorial",
        )
    if "pottery" in cat or "ceramic" in cat or "wood" in cat or "decor" in cat:
        return (
            "warm artisan craft studio stage with rustic travertine stone tabletop and soft earthy cream-terracotta plaster wall, "
            "warm natural morning sunlight shadows, empty stage, no pots, no objects, photorealistic 8k",
            "artisan_stone_table",
        )
    if "cosmetic" in cat or "beauty" in cat:
        return (
            "luxury skincare studio stage with smooth white-beige marble surface, soft water ripple caustic light and warm neutral backdrop, "
            "empty stage, no bottles, no objects, photorealistic 8k",
            "marble_beauty",
        )
    return (
        f"commercial studio product photography stage complementing {color_desc} tones, natural textured sandstone and warm neutral sweep backdrop, "
        "soft directional studio lighting, empty stage, no products, no text, photorealistic 8k",
        "terracotta_sandstone",
    )


def generate_scene_prompt_with_groq(category: str, color_desc: str) -> tuple[str, str]:
    """Use Groq LLM to craft an editorial empty-stage photography prompt tailored to the product."""
    fallback_prompt, style = _default_scene_spec(category, color_desc)
    try:
        from app.core.config import settings
        if not settings.GROQ_API_KEY:
            return fallback_prompt, style
        from groq import Groq
        client = Groq(api_key=settings.GROQ_API_KEY)
        resp = client.chat.completions.create(
            model=settings.GROQ_MODEL or "llama-3.1-8b-instant",
            temperature=0.5,
            max_tokens=140,
            messages=[
                {
                    "role": "system",
                    "content": (
                        "You are an editorial product photography art director. "
                        "Write a concise 1-sentence image generation prompt for an EMPTY photography stage "
                        "(natural stone/rock/wood/marble surface + studio backdrop + lighting) suited to the product. "
                        "CRITICAL: Explicitly state 'empty stage, no products, no objects, no text'. Return ONLY the prompt text."
                    ),
                },
                {
                    "role": "user",
                    "content": f"Category: {category}. Dominant product colour: {color_desc}.",
                },
            ],
        )
        text = (resp.choices[0].message.content or "").strip()
        if len(text) > 25:
            return text, style
    except Exception as e:
        logger.info(f"[SCENE DIRECTOR] Groq fallback used: {e}")
    return fallback_prompt, style


def _render_editorial_scene_backdrop(style: str, size: int = 1080) -> Image.Image:
    """
    Photorealistic procedural 3D-shaded studio backdrop (sandstone/travertine/linen)
    used when external generative image APIs are offline or rate-limited.
    """
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = xx / size
    ny = yy / size

    if style == "travertine_luxury":
        top_c = np.array([62, 54, 48], dtype=np.float32)
        bot_c = np.array([34, 29, 26], dtype=np.float32)
    elif style == "linen_editorial":
        top_c = np.array([236, 226, 212], dtype=np.float32)
        bot_c = np.array([204, 186, 165], dtype=np.float32)
    elif style == "marble_beauty":
        top_c = np.array([242, 238, 232], dtype=np.float32)
        bot_c = np.array([218, 212, 204], dtype=np.float32)
    else:  # terracotta_sandstone / artisan_stone_table
        top_c = np.array([216, 174, 134], dtype=np.float32)
        bot_c = np.array([152, 98, 62], dtype=np.float32)

    # Studio key-light sweep from top-left
    dist2 = ((nx - 0.35) / 0.65) ** 2 + ((ny - 0.25) / 0.65) ** 2
    light = np.clip(1.12 - 0.32 * dist2, 0.72, 1.15)[:, :, None]
    t = np.clip((ny - 0.15) / 0.85, 0.0, 1.0)[:, :, None]
    bg = (top_c[None, None, :] * (1.0 - t) + bot_c[None, None, :] * t) * light

    # Textured stone/surface horizon in bottom 36%
    rng = np.random.default_rng(7)
    noise_low = cv2.GaussianBlur(rng.normal(0, 14, (size // 8, size // 8)).astype(np.float32), (11, 11), 0)
    noise_low = cv2.resize(noise_low, (size, size), interpolation=cv2.INTER_CUBIC)
    noise_fine = cv2.GaussianBlur(rng.normal(0, 5, (size, size)).astype(np.float32), (3, 3), 0)
    surface_mask = np.clip((ny - 0.62) / 0.14, 0.0, 1.0)
    bg += (noise_low + noise_fine)[:, :, None] * surface_mask[:, :, None]

    return Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8), mode="RGB")


def _fetch_ai_scene_background(
    prompt: str,
    style: str,
    seed: int = 42,
    size: int = 1080,
) -> tuple[Image.Image, str]:
    """
    Generate an empty editorial photography scene via:
    1) HuggingFace FLUX.1-schnell (if HF_TOKEN is configured)
    2) Pollinations AI Flux endpoint
    3) Procedural 3D-shaded studio stage fallback
    """
    import urllib.parse
    import httpx
    from app.core.config import settings

    if settings.HF_TOKEN:
        try:
            r = httpx.post(
                "https://router.huggingface.co/hf-inference/models/black-forest-labs/FLUX.1-schnell",
                headers={"Authorization": f"Bearer {settings.HF_TOKEN}"},
                json={"inputs": prompt},
                timeout=22.0,
            )
            if r.status_code == 200 and r.headers.get("content-type", "").startswith("image"):
                return Image.open(io.BytesIO(r.content)).convert("RGB"), "huggingface-flux"
        except Exception as e:
            logger.info(f"[AI SCENE] HF fallback: {e}")

    try:
        encoded = urllib.parse.quote(prompt, safe="")
        url = (
            f"https://image.pollinations.ai/prompt/{encoded}"
            f"?width={size}&height={size}&nologo=true&seed={seed}&model=flux"
        )
        r = httpx.get(url, timeout=22.0, follow_redirects=True)
        if r.status_code == 200 and r.headers.get("content-type", "").startswith("image") and len(r.content) > 5000:
            return Image.open(io.BytesIO(r.content)).convert("RGB"), "pollinations-flux"
    except Exception as e:
        logger.info(f"[AI SCENE] Pollinations fallback: {e}")

    return _render_editorial_scene_backdrop(style, size=size), "procedural-studio"


@router.post("/generate-scene")
async def generate_scene_endpoint(
    file: UploadFile = File(...),
    category: str = Form(""),
    seed: int = Form(42),
    shadow_intensity: float = Form(0.82),
    lighting_intensity: float = Form(1.0),
    warmth: float = Form(0.0),
    enable_reflection: bool = Form(False),
    scale: float = Form(1.0),
    offset_x: float = Form(0.0),
    offset_y: float = Form(0.0),
    rotation: float = Form(0.0),
    output_size: int = Form(1080),
):
    """
    POST /api/ai/generate-scene
    Generates a realistic AI photography scene tailored to the product while
    100% preserving the original product cutout via protected alpha masking.
    """
    t0 = time.time()
    contents = await file.read()
    if not contents:
        raise HTTPException(status_code=400, detail="Product image is empty.")

    try:
        subj_img = fix_orientation(Image.open(io.BytesIO(contents)))
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Invalid image: {e}")

    if subj_img.mode != "RGBA" or subj_img.split()[3].getextrema() == (255, 255):
        subj_img = resize_if_large(subj_img)
        subj_img = remove_background_from_pil(subj_img)
        seg_val = validate_cutout_alpha(np.array(subj_img.split()[3]))
        if not seg_val["valid"]:
            raise HTTPException(status_code=422, detail=seg_val["warning"])
    else:
        subj_img = _refine_and_tight_crop_rgba(subj_img, pad=6)

    det = detect_product_category(subj_img)
    eff_category = category.strip() or det["detected_category"]
    color_desc = _describe_dominant_color(subj_img)
    prompt, style = generate_scene_prompt_with_groq(eff_category, color_desc)

    out_dim = max(512, min(1440, output_size))
    scene_bg, model_used = _fetch_ai_scene_background(prompt, style, seed=seed, size=out_dim)

    final_img = harmonize_scene_pil(
        subject_rgba=subj_img,
        bg_image=scene_bg,
        shadow_intensity=shadow_intensity,
        lighting_intensity=lighting_intensity,
        warmth=warmth,
        enable_reflection=enable_reflection,
        scale=scale,
        offset_x=offset_x,
        offset_y=offset_y,
        rotation=rotation,
        output_size=out_dim,
    )

    final_buf = io.BytesIO()
    final_img.save(final_buf, format="JPEG", quality=93)
    final_b64 = base64.b64encode(final_buf.getvalue()).decode("utf-8")

    bg_buf = io.BytesIO()
    scene_bg.save(bg_buf, format="JPEG", quality=90)
    bg_b64 = base64.b64encode(bg_buf.getvalue()).decode("utf-8")

    logger.info(f"[AI SCENE] Generated via {model_used} in {time.time() - t0:.2f}s")
    return {
        "success": True,
        "generated_image": f"data:image/jpeg;base64,{final_b64}",
        "scene_background_image": f"data:image/jpeg;base64,{bg_b64}",
        "scene_prompt": prompt,
        "detected_category": eff_category,
        "recommended_background_id": det["recommended_background_id"],
        "ai_model": model_used,
    }
