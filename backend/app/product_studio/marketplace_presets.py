"""Configurable marketplace image presets and compliance rules."""

from __future__ import annotations

from typing import Any, Dict


MARKETPLACE_PRESETS: Dict[str, Dict[str, Any]] = {
    "amazon_india": {
        "id": "amazon_india",
        "display_name": "Amazon India",
        "min_resolution": 1000,
        "recommended_resolution": 1600,
        "max_resolution": 10000,
        "preferred_aspect_ratio": "1:1",
        "min_aspect_ratio": 0.8,
        "max_aspect_ratio": 1.25,
        "max_images": 9,
        "allowed_formats": ["JPEG", "PNG", "WEBP"],
        "export_format": "JPEG",
        "main_image": {
            "pure_white_required": True,
            "min_white_rgb": 248,
            "min_coverage": 0.85,
            "max_coverage": 0.94,
            "allow_text": False,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "allow_shadow": False,
            "guidelines": [
                "Pure white background (RGB 255, 255, 255) required.",
                "Product must fill at least 85% of the frame.",
                "Product must be centered with accurate proportions.",
                "No promotional text, watermarks, or decorative elements.",
                "Minimum 1000px on longest side for zoom support.",
            ],
        },
        "secondary_image": {
            "pure_white_required": False,
            "min_coverage": 0.55,
            "max_coverage": 0.96,
            "allow_text": True,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "guidelines": [
                "Minimum 1000px on longest side recommended.",
                "Preserve exact product identity and proportions.",
                "No misleading accessories not included in the box.",
                "No watermarks or competitor logos.",
            ],
        },
        "category_overrides": {
            "jewellery": {"min_coverage": 0.80, "min_resolution": 1000},
            "clothing": {"preferred_aspect_ratio": "4:5", "min_aspect_ratio": 0.65, "max_aspect_ratio": 1.1},
        },
    },
    "flipkart": {
        "id": "flipkart",
        "display_name": "Flipkart",
        "min_resolution": 1000,
        "recommended_resolution": 1500,
        "max_resolution": 8000,
        "preferred_aspect_ratio": "1:1",
        "min_aspect_ratio": 0.75,
        "max_aspect_ratio": 1.33,
        "max_images": 8,
        "allowed_formats": ["JPEG", "PNG", "WEBP"],
        "export_format": "JPEG",
        "main_image": {
            "pure_white_required": True,
            "min_white_rgb": 245,
            "min_coverage": 0.80,
            "max_coverage": 0.93,
            "allow_text": False,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "allow_shadow": True,
            "guidelines": [
                "Clean white or light neutral studio background required.",
                "Product must cover 80%+ of the image frame.",
                "Centre the product with clear edges and zero text overlays.",
                "Minimum 1000px resolution recommended.",
            ],
        },
        "secondary_image": {
            "pure_white_required": False,
            "min_coverage": 0.50,
            "max_coverage": 0.96,
            "allow_text": True,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "guidelines": [
                "Show actual product details, dimensions, or lifestyle usage.",
                "No watermarks or misleading claims.",
            ],
        },
        "category_overrides": {
            "clothing": {"preferred_aspect_ratio": "3:4", "min_aspect_ratio": 0.65, "max_aspect_ratio": 1.05},
        },
    },
    "shopify": {
        "id": "shopify",
        "display_name": "Shopify",
        "min_resolution": 800,
        "recommended_resolution": 2048,
        "max_resolution": 5000,
        "preferred_aspect_ratio": "1:1",
        "min_aspect_ratio": 0.66,
        "max_aspect_ratio": 1.5,
        "max_images": 15,
        "allowed_formats": ["JPEG", "PNG", "WEBP"],
        "export_format": "JPEG",
        "main_image": {
            "pure_white_required": False,
            "min_white_rgb": 235,
            "min_coverage": 0.75,
            "max_coverage": 0.92,
            "allow_text": False,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "allow_shadow": True,
            "guidelines": [
                "High-resolution square (2048x2048 recommended, min 800px).",
                "Consistent clean studio background across store catalog.",
                "Product centered with balanced margins and natural shadow.",
                "No promotional banners or watermarks.",
            ],
        },
        "secondary_image": {
            "pure_white_required": False,
            "min_coverage": 0.50,
            "max_coverage": 0.96,
            "allow_text": True,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "guidelines": [
                "Maintain consistent aspect ratio across all gallery images.",
                "Showcase craftsmanship, dimensions, and realistic lifestyle context.",
            ],
        },
        "category_overrides": {},
    },
    "generic_ecommerce": {
        "id": "generic_ecommerce",
        "display_name": "Generic Ecommerce",
        "min_resolution": 800,
        "recommended_resolution": 1200,
        "max_resolution": 8000,
        "preferred_aspect_ratio": "1:1",
        "min_aspect_ratio": 0.75,
        "max_aspect_ratio": 1.33,
        "max_images": 12,
        "allowed_formats": ["JPEG", "PNG", "WEBP"],
        "export_format": "JPEG",
        "main_image": {
            "pure_white_required": True,
            "min_white_rgb": 245,
            "min_coverage": 0.80,
            "max_coverage": 0.93,
            "allow_text": False,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "allow_shadow": True,
            "guidelines": [
                "Clean white studio background with centered product.",
                "Product covers 80–90% of the frame.",
                "No promotional text, badges, or watermarks.",
            ],
        },
        "secondary_image": {
            "pure_white_required": False,
            "min_coverage": 0.50,
            "max_coverage": 0.96,
            "allow_text": True,
            "allow_watermarks": False,
            "allow_promotional_badges": False,
            "guidelines": [
                "Clear, sharp product photos preserving true colour and texture.",
            ],
        },
        "category_overrides": {},
    },
}


def get_marketplace_preset(marketplace: str, category: str = "") -> Dict[str, Any]:
    """Return marketplace preset merged with any category-specific overrides."""
    base = dict(MARKETPLACE_PRESETS.get(marketplace, MARKETPLACE_PRESETS["generic_ecommerce"]))
    main_cfg = dict(base.get("main_image", {}))
    sec_cfg = dict(base.get("secondary_image", {}))
    overrides = base.get("category_overrides", {}) or {}
    cat_lower = (category or "").lower()
    for key, ov in overrides.items():
        if key in cat_lower:
            for k, v in ov.items():
                if k in main_cfg:
                    main_cfg[k] = v
                else:
                    base[k] = v
    base["main_image"] = main_cfg
    base["secondary_image"] = sec_cfg
    return base


def get_role_guidelines(marketplace: str, role: str, category: str = "") -> list[str]:
    """Return role-specific and marketplace-specific editing/compliance guidelines."""
    preset = get_marketplace_preset(marketplace, category)
    if role == "main_image":
        return list(preset["main_image"].get("guidelines", []))
    if role == "lifestyle":
        return [
            "Generate an attractive, realistic environment suited to the craft.",
            "Preserve exact product identity, colour, and proportions.",
            "Do not add accessories that are not included in the box.",
            *preset["secondary_image"].get("guidelines", []),
        ]
    if role == "dimensions":
        return [
            "Display only verified user-provided measurements.",
            "Never estimate or invent dimensions from photographs.",
            "Use clean measurement arrows and legible labels.",
        ]
    if role == "interior_view":
        return [
            "Show actual interior or open product from uploaded photo.",
            "Improve shadow visibility, brightness, and sharpness.",
            "Preserve actual compartments; never invent missing features.",
        ]
    if role == "product_details":
        return [
            "Highlight actual texture, material, and craftsmanship.",
            "Improve micro-contrast, sharpness, and balanced lighting.",
        ]
    if role == "package_contents":
        return [
            "Display only items the customer actually receives.",
            "Use verified package contents and uploaded packaging/item photos.",
        ]
    return list(preset["secondary_image"].get("guidelines", []))
