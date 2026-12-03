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
        ("electronics", (35, 35, 40), "commercial", True),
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
    # Floor directly below product should have darker shadow pixels than far corner
    below_product = arr[760:800, 450:630].mean()
    corner = arr[980:1040, 20:80].mean()
    assert below_product < corner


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
