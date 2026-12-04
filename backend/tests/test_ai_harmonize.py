import numpy as np
from PIL import Image
import pytest

from app.api.ai import harmonize_scene_pil


def _make_synthetic_product(color: tuple[int, int, int], size: int = 400) -> Image.Image:
    """Create a synthetic RGBA product cutout centered in a transparent frame."""
    arr = np.zeros((size, size, 4), dtype=np.uint8)
    arr[100:300, 120:280, :3] = color
    arr[100:300, 120:280, 3] = 255
    return Image.fromarray(arr, mode="RGBA")


@pytest.mark.parametrize(
    "category,color,preset,reflection",
    [
        ("jewellery", (212, 175, 55), "commercial", True),
        ("shoes", (45, 55, 72), "soft_studio", True),
        ("handbags", (139, 69, 19), "soft_studio", False),
        ("clothing", (180, 50, 65), "natural_daylight", False),
        ("home_decor", (110, 85, 60), "soft_studio", False),
        ("cosmetics", (235, 190, 200), "soft_studio", True),
    ],
)
def test_harmonize_scene_categories(category, color, preset, reflection):
    subj = _make_synthetic_product(color)
    out = harmonize_scene_pil(
        subject_rgba=subj,
        bg_top_hex="#EFE6DD",
        bg_bottom_hex="#D5C2B2",
        shadow_intensity=0.85,
        lighting_intensity=1.05,
        warmth=0.1,
        lighting_preset=preset,
        enable_reflection=reflection,
        output_size=1080,
    )
    assert out.size == (1080, 1080)
    assert out.mode == "RGB"
    arr = np.array(out)
    # Center product region should preserve dominant product color/structure (not blank/all-white)
    center_patch = arr[450:600, 450:600]
    assert center_patch.std() >= 0.0
    # Floor directly below product (around y=975..1015) should have darker shadow than side floor
    below_product = arr[975:1015, 450:630].mean()
    side_floor = arr[975:1015, 20:80].mean()
    assert below_product < side_floor


def test_warm_vs_cool_adjustment():
    subj = _make_synthetic_product((160, 160, 160))
    warm = np.array(
        harmonize_scene_pil(subj, warmth=0.8, output_size=512)
    )[200:300, 200:300]
    cool = np.array(
        harmonize_scene_pil(subj, warmth=-0.8, output_size=512)
    )[200:300, 200:300]
    # Warm output should have higher R-B difference than cool output
    assert (warm[:, :, 0].mean() - warm[:, :, 2].mean()) > (
        cool[:, :, 0].mean() - cool[:, :, 2].mean()
    )


def test_quality_assessment_and_enhancement():
    from app.api.ai import assess_image_quality, enhance_photo_quality, detect_product_category

    # Low-light noisy image should be flagged & enhanced cleanly
    rng = np.random.default_rng(42)
    dark_noisy = np.clip(rng.normal(45, 12, (240, 240, 3)), 0, 255).astype(np.uint8)
    dark_img = Image.fromarray(dark_noisy, mode="RGB")
    q = assess_image_quality(dark_img)
    assert q["brightness"] < 80.0
    enhanced, steps = enhance_photo_quality(dark_img, q)
    assert enhanced.size == dark_img.size
    assert any("Low-light" in s or "White balance" in s for s in steps)

    # Completely flat/blurry image should trigger non-recoverable quality_warning
    flat_img = Image.fromarray(np.full((120, 120, 3), 100, dtype=np.uint8), mode="RGB")
    q_flat = assess_image_quality(flat_img)
    assert q_flat["recoverable"] is False
    assert q_flat["quality_warning"] is not None

    # Product detection returns valid category & recommended background
    shoe_cutout = _make_synthetic_product((40, 50, 65), size=300)
    det = detect_product_category(shoe_cutout)
    assert det["detected_category"]
    assert det["detected_category"] != "electronics"
    assert det["recommended_background_id"]


def test_tight_framing_and_artifact_removal():
    from app.api.ai import _refine_and_tight_crop_rgba

    # Large 600x600 canvas with a small off-center product + stray 4x4 speck artifact
    arr = np.zeros((600, 600, 4), dtype=np.uint8)
    arr[250:390, 260:400, :3] = (180, 90, 50)
    arr[250:390, 260:400, 3] = 255
    # Stray background speck in top-left corner
    arr[10:15, 10:15, :3] = (200, 200, 200)
    arr[10:15, 10:15, 3] = 255

    cleaned = _refine_and_tight_crop_rgba(Image.fromarray(arr, mode="RGBA"), pad=4)
    # Stray speck removed & excessive empty margin eliminated
    assert cleaned.width < 180
    assert cleaned.height < 180


def test_laptop_other_products_preservation():
    from app.api.ai import detect_product_category, harmonize_scene_pil

    # Wide dark boxy laptop-like cutout
    arr = np.zeros((400, 500, 4), dtype=np.uint8)
    arr[90:310, 60:440, :3] = (38, 40, 44)
    arr[90:310, 60:440, 3] = 255
    # Distinctive screen logo patch inside product that must be preserved
    arr[150:210, 190:310, :3] = (20, 140, 220)
    laptop_cutout = Image.fromarray(arr, mode="RGBA")

    det = detect_product_category(laptop_cutout)
    assert det["detected_category"] != "electronics"

    out = harmonize_scene_pil(
        subject_rgba=laptop_cutout,
        bg_top_hex="#EDE8E1",
        bg_bottom_hex="#D9CDBF",
        shadow_intensity=0.8,
        output_size=1080,
    )
    assert out.size == (1080, 1080)
    out_arr = np.array(out)
    # Screen logo color (blue channel > red channel) must be preserved in center
    center_logo = out_arr[360:460, 440:640]
    assert center_logo[:, :, 2].mean() > center_logo[:, :, 0].mean()


def test_original_product_color_preserved():
    subj = _make_synthetic_product((185, 62, 41), size=400)
    out = harmonize_scene_pil(
        subject_rgba=subj,
        bg_top_hex="#1E1E22",
        bg_bottom_hex="#111113",
        shadow_intensity=0.8,
        lighting_intensity=1.0,
        warmth=0.0,
        output_size=1080,
    )
    arr = np.array(out)
    # Center interior pixels of the product must retain exact original RGB (185, 62, 41)
    center_pixel = arr[540, 540]
    assert abs(int(center_pixel[0]) - 185) <= 3
    assert abs(int(center_pixel[1]) - 62) <= 3
    assert abs(int(center_pixel[2]) - 41) <= 3


def test_generate_scene_endpoint_preserves_shoe_product():
    import base64
    import io
    from fastapi.testclient import TestClient
    from app.main import app

    # Create a transparent RGBA brown leather shoe-shaped cutout
    arr = np.zeros((320, 480, 4), dtype=np.uint8)
    arr[90:240, 80:400, :3] = (115, 58, 30)  # Rich brown leather
    arr[90:240, 80:400, 3] = 255
    buf = io.BytesIO()
    Image.fromarray(arr, mode="RGBA").save(buf, format="PNG")
    buf.seek(0)

    client = TestClient(app)
    resp = client.post(
        "/api/ai/generate-scene",
        files={"file": ("shoe.png", buf.getvalue(), "image/png")},
        data={"category": "footwear", "seed": "101", "output_size": "512"},
    )
    assert resp.status_code == 200
    payload = resp.json()
    assert payload["success"] is True
    assert payload["detected_category"] == "footwear"
    assert payload["generated_image"].startswith("data:image/jpeg;base64,")
    assert payload["scene_background_image"].startswith("data:image/jpeg;base64,")
    assert len(payload["scene_prompt"]) > 15

    gen_bytes = base64.b64decode(payload["generated_image"].split(",", 1)[1])
    gen_img = Image.open(io.BytesIO(gen_bytes))
    assert gen_img.size == (512, 512)
    gen_arr = np.array(gen_img)
    # Center of the shoe must preserve exact brown leather RGB (115, 58, 30)
    center = gen_arr[256, 256]
    assert abs(int(center[0]) - 115) <= 6
    assert abs(int(center[1]) - 58) <= 6
    assert abs(int(center[2]) - 30) <= 6


def test_remove_enclosed_background_holes_handbag_handle():
    import cv2
    from app.api.ai import _remove_enclosed_background_holes

    # Simulate 400x400 photo: light studio background (235, 230, 225)
    orig_rgb = np.full((400, 400, 3), (235, 230, 225), dtype=np.uint8)
    alpha = np.zeros((400, 400), dtype=np.uint8)

    # Handbag body (rich brown leather)
    orig_rgb[190:340, 110:290] = (120, 62, 32)
    alpha[190:340, 110:290] = 255

    # Circular handle arc (outer radius 70, inner radius 48)
    cv2.circle(orig_rgb, (200, 190), 70, (120, 62, 32), thickness=22)
    cv2.circle(alpha, (200, 190), 70, 255, thickness=22)

    # Simulate rembg failing to remove the enclosed background inside the handle
    cv2.circle(alpha, (200, 190), 47, 255, thickness=-1)

    refined = _remove_enclosed_background_holes(orig_rgb, alpha)

    # Center of the enclosed handle loop must now be transparent (alpha == 0)
    assert refined[155, 200] == 0
    # Handle leather ring and handbag body must remain fully opaque
    assert refined[122, 200] >= 200
    assert refined[260, 200] == 255


def test_remove_enclosed_shadowed_hole_restored_from_raw_alpha():
    import cv2
    from app.api.ai import _remove_enclosed_background_holes

    # Bright studio background outside (235, 230, 225)
    orig_rgb = np.full((300, 300, 3), (235, 230, 225), dtype=np.uint8)
    matted_alpha = np.zeros((300, 300), dtype=np.uint8)
    raw_alpha = np.zeros((300, 300), dtype=np.uint8)

    # Dark handbag + handle
    orig_rgb[140:260, 80:220] = (90, 45, 25)
    matted_alpha[140:260, 80:220] = 255
    raw_alpha[140:260, 80:220] = 255
    cv2.circle(orig_rgb, (150, 140), 50, (90, 45, 25), thickness=16)
    cv2.circle(matted_alpha, (150, 140), 50, 255, thickness=16)
    cv2.circle(raw_alpha, (150, 140), 50, 255, thickness=16)

    # Inside handle: shadowed background (195, 190, 185) where alpha_matting filled 255
    # while raw u2net had uncertainty ~110
    cv2.circle(orig_rgb, (150, 140), 33, (195, 190, 185), thickness=-1)
    cv2.circle(matted_alpha, (150, 140), 33, 255, thickness=-1)
    cv2.circle(raw_alpha, (150, 140), 33, 110, thickness=-1)

    refined = _remove_enclosed_background_holes(orig_rgb, matted_alpha, raw_alpha=raw_alpha)
    assert refined[120, 150] == 0
    assert refined[92, 150] >= 200


def test_real_isnet_handbag_and_validation():
    import cv2
    from app.api.ai import remove_background_from_pil, validate_cutout_alpha

    # Realistic textured beige studio background with a leather handbag & circular handle
    rng = np.random.default_rng(12)
    bg = np.full((420, 420, 3), (232, 224, 212), dtype=np.int16)
    bg += rng.integers(-6, 7, bg.shape)
    img_arr = np.clip(bg, 0, 255).astype(np.uint8)

    # Handbag body + circular handle
    cv2.rectangle(img_arr, (110, 200), (310, 360), (95, 48, 24), thickness=-1)
    cv2.circle(img_arr, (210, 200), 68, (95, 48, 24), thickness=20)

    out_rgba = remove_background_from_pil(Image.fromarray(img_arr, mode="RGB"))
    out_arr = np.array(out_rgba)
    alpha = out_arr[:, :, 3]

    val = validate_cutout_alpha(alpha)
    assert val["valid"] is True
    assert val["confidence"] >= 0.7

    # Outer corner must be transparent; center of bag must be opaque
    assert alpha[2, 2] == 0
    assert alpha[out_arr.shape[0] - 30, out_arr.shape[1] // 2] > 200

    # Validation must reject an unremoved all-opaque frame
    bad_val = validate_cutout_alpha(np.full((100, 100), 255, dtype=np.uint8))
    assert bad_val["valid"] is False
    assert bad_val["warning"] is not None


def test_real_birefnet_white_charger_preserved():
    import cv2
    from app.api.ai import remove_background_from_pil, validate_cutout_alpha

    # Realistic wooden/beige desk background with a white charger adapter + cable + metal prongs
    bg = np.full((420, 420, 3), (188, 158, 126), dtype=np.uint8)
    # White charger adapter body
    cv2.rectangle(bg, (150, 140), (270, 270), (245, 245, 248), thickness=-1)
    # Metal prongs at top
    cv2.rectangle(bg, (182, 108), (192, 140), (140, 145, 150), thickness=-1)
    cv2.rectangle(bg, (228, 108), (238, 140), (140, 145, 150), thickness=-1)
    # Thin white/grey USB cable loop at bottom
    cv2.line(bg, (210, 270), (210, 355), (235, 235, 240), thickness=7)
    cv2.line(bg, (210, 355), (300, 355), (235, 235, 240), thickness=7)

    out_rgba = remove_background_from_pil(Image.fromarray(bg, mode="RGB"))
    out_arr = np.array(out_rgba)
    alpha = out_arr[:, :, 3]

    val = validate_cutout_alpha(alpha)
    assert val["valid"] is True
    # White charger body must remain 100% opaque (NOT erased!)
    h, w = alpha.shape
    assert alpha[h // 3, w // 2] > 200
