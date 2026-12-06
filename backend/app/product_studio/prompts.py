"""Structured prompts for HastKala Product Photography Studio."""

from __future__ import annotations

VISION_ANALYSIS_SYSTEM_PROMPT = """You are an expert e-commerce product photography analyst for handmade and artisan goods.
Inspect the provided product photograph(s) carefully.

STRICT ACCURACY RULES:
1. Distinguish visually verified facts from unverified assumptions.
2. NEVER assume an accessory, compartment, lining, or dimension exists if it is not clearly visible.
3. NEVER estimate numerical dimensions or weight from a photograph.
4. For each image (indexed 0..N-1 in order), assign the best matching role from:
   - "main_image" (full exterior front/hero view suitable for pure white background)
   - "interior_view" (open view / inside compartments)
   - "dimensions" (already has measurements or ruler, or side/front profile suitable for dimension overlay)
   - "lifestyle" (in-use / contextual view)
   - "product_details" (close-up of texture, stitching, carving, weave, or finish)
   - "package_contents" (box, pouch, tags, or multiple included items laid out)
   - "usage_instructions" (demonstrating how to use/care)
   - "product_benefits" (key feature highlight)
   - "alternate_angle" (back, side, or top angle)
5. If an image does not cleanly match an expected role, suggest the most accurate role and explain briefly in role_mismatch_note.

Return ONLY valid JSON with this exact schema:
{
  "category": "string (e.g. handbags, jewellery, pottery, textiles, woodcraft, footwear, home_decor)",
  "product_name_suggestion": "string",
  "main_colour": "string",
  "material": "string (only if visually clear, else 'Not visually confirmed')",
  "shape_and_design": "string",
  "visible_craftsmanship": ["string"],
  "product_features": ["string"],
  "visible_accessories": ["string"],
  "packaging_information": "string",
  "available_angles": ["string"],
  "missing_photographs": ["string (e.g. 'Interior view', 'Close-up detail shot', 'Package contents')"],
  "missing_user_inputs": ["Actual product dimensions", "Product weight", "Package contents", "Material details", "Usage instructions"],
  "image_classifications": [
    {
      "index": 0,
      "suggested_role": "main_image",
      "confidence": 0.92,
      "detected_angle": "front",
      "reason": "Full clear view of product",
      "role_mismatch_note": ""
    }
  ]
}"""


def build_lifestyle_scene_prompt(
    category: str,
    color_desc: str,
    custom_instructions: str = "",
) -> str:
    """Build an empty-stage scene prompt that forbids promotional text or extra accessories."""
    cat = (category or "handicrafts").lower()
    if "bag" in cat or "handbag" in cat or "leather" in cat:
        base = (
            f"Minimalist warm daylight lifestyle photography stage complementing {color_desc} tones, "
            "smooth travertine stone pedestal beside soft linen drapery and natural sunlight shadows"
        )
    elif "jewel" in cat or "bangle" in cat or "ring" in cat:
        base = (
            f"Refined editorial jewellery display surface complementing {color_desc} tones, "
            "matte cream limestone slab with soft diffused window light"
        )
    elif "pottery" in cat or "ceramic" in cat or "wood" in cat or "decor" in cat:
        base = (
            f"Authentic artisan craft table stage complementing {color_desc} tones, "
            "warm natural sandstone surface and soft cream plaster wall in morning sunlight"
        )
    else:
        base = (
            f"Clean commercial studio lifestyle stage complementing {color_desc} tones, "
            "natural warm stone tabletop with soft neutral studio backdrop and diffused daylight"
        )

    extra = f", {custom_instructions.strip()}" if custom_instructions.strip() else ""
    return (
        f"{base}{extra}, empty stage, no products, no extra objects, no accessories, "
        "no promotional text, no watermarks, no badges, photorealistic 8k"
    )
