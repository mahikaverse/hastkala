"""Dynamic category-based image-role templates and capture instructions."""

from __future__ import annotations

from typing import Any, Dict, List

CATEGORIES: List[str] = [
    "Home Decor",
    "Jewellery",
    "Clothing and Textiles",
    "Pottery and Ceramics",
    "Wooden Crafts",
    "Paintings and Artwork",
    "Handmade Accessories",
    "Other Handmade Products",
]


def _g(
    angle: str,
    positioning: str,
    distance: str,
    lighting: str,
    background: str,
    visible: str,
    avoid: str,
    ref: str,
) -> Dict[str, str]:
    return {
        "angle": angle,
        "positioning": positioning,
        "distance": distance,
        "lighting": lighting,
        "background": background,
        "must_be_visible": visible,
        "avoid": avoid,
        "reference_example": ref,
    }


CATEGORY_SLOT_TEMPLATES: Dict[str, List[Dict[str, Any]]] = {
    "Home Decor": [
        {
            "role": "main_image",
            "title": "Main Product View",
            "required": True,
            "guidance": _g(
                "Straight-on front angle at eye level",
                "Place centered upright on a flat surface",
                "2–3 feet away leaving slight margin around edges",
                "Bright diffused natural daylight from the side",
                "Plain light neutral wall or sheet",
                "Entire piece from base to top with full silhouette",
                "Cut-off corners, harsh flash glare, cluttered objects",
                "Centered hero shot showing complete decor piece",
            ),
        },
        {
            "role": "alternate_angle",
            "title": "Front / Side / Back View",
            "required": True,
            "guidance": _g(
                "45-degree side or back angle",
                "Rotate piece to show depth and rear finish",
                "2–3 feet away",
                "Even ambient daylight",
                "Clean neutral backdrop",
                "Thickness, back hooks/mounts, and side profile",
                "Strong shadows hiding back craftsmanship",
                "Three-quarter profile showing depth and side finish",
            ),
        },
        {
            "role": "product_details",
            "title": "Texture and Craftsmanship",
            "required": True,
            "guidance": _g(
                "Close-up macro angle",
                "Hold camera steady parallel to surface",
                "8–12 inches away",
                "Soft raking side light to reveal texture",
                "Tight crop on surface detail",
                "Hand-painting, carving, inlay, or brushwork texture",
                "Motion blur or digital zoom",
                "Crisp macro close-up of artisan surface work",
            ),
        },
        {
            "role": "lifestyle",
            "title": "Lifestyle Placement",
            "required": False,
            "guidance": _g(
                "Natural room perspective",
                "Place on clean shelf, console, or table",
                "3–4 feet away",
                "Warm natural indoor daylight",
                "Uncluttered room setting",
                "Real scale in a living space",
                "Messy cords or unrelated clutter",
                "Styled on a clean wooden console with soft daylight",
            ),
        },
        {
            "role": "dimensions",
            "title": "Dimensions or Package Contents",
            "required": False,
            "guidance": _g(
                "Straight-on front view",
                "Include full product (or laid-out box contents)",
                "2–3 feet away",
                "Even bright lighting",
                "Clean plain surface",
                "Full length/width/height boundaries",
                "Tilted perspective distorting proportions",
                "Front shot ready for verified measurement labels",
            ),
        },
    ],
    "Clothing and Textiles": [
        {
            "role": "main_image",
            "title": "Main Full Product View",
            "required": True,
            "guidance": _g(
                "Straight-on front view",
                "Hang neatly or lay flat completely unwrinkled",
                "3–4 feet away",
                "Bright even daylight (no yellow bulb cast)",
                "Plain white or light neutral wall/bedsheet",
                "Full garment/textile including pallu or hem",
                "Folded creases, cropped sleeves/borders",
                "Full-length flat-lay or clean hanger view",
            ),
        },
        {
            "role": "alternate_angle",
            "title": "Back / Alternate View",
            "required": True,
            "guidance": _g(
                "Straight-on back or open spread",
                "Turn garment around or unfold full width",
                "3–4 feet away",
                "Even natural daylight",
                "Plain neutral surface",
                "Back neckline, motifs, and drape length",
                "Harsh shadows across fabric folds",
                "Full back/unfolded spread showing motif balance",
            ),
        },
        {
            "role": "product_details",
            "title": "Fabric Texture",
            "required": True,
            "guidance": _g(
                "Close-up top-down",
                "Smooth fabric flat on table",
                "6–10 inches away",
                "Natural window light",
                "Full frame filled with weave",
                "Thread count, handloom weave, and true colour",
                "Overexposure washing out colour",
                "Macro shot of handwoven threads and texture",
            ),
        },
        {
            "role": "product_details",
            "title": "Border / Stitching Detail",
            "required": False,
            "guidance": _g(
                "Close-up angled slightly",
                "Focus on zari border, block print, or embroidery",
                "8–12 inches away",
                "Soft side daylight",
                "Fabric fills frame",
                "Embroidery knots, piping, and border finish",
                "Blurry edge or flash reflection on zari",
                "Crisp close-up of embroidered border",
            ),
        },
        {
            "role": "lifestyle",
            "title": "Draping or Usage View",
            "required": False,
            "guidance": _g(
                "Full or 3/4 view",
                "Drape naturally on mannequin or fold over chair",
                "3–5 feet away",
                "Soft natural daylight",
                "Clean minimal backdrop",
                "How the fabric falls and drapes",
                "Distracting busy backgrounds",
                "Draped textile showing natural fall and flow",
            ),
        },
    ],
    "Jewellery": [
        {
            "role": "main_image",
            "title": "Main Product View",
            "required": True,
            "guidance": _g(
                "Top-down or 30-degree front angle",
                "Center piece neatly on matte light surface",
                "10–14 inches away",
                "Diffused soft daylight (use tissue/curtain to soften)",
                "Matte white/cream card (avoid glossy paper)",
                "Complete necklace/bangles/earrings symmetrically",
                "Harsh mirror glare and camera reflection",
                "Clean symmetrical top-down jewellery hero shot",
            ),
        },
        {
            "role": "lifestyle",
            "title": "Worn / Scale View",
            "required": True,
            "guidance": _g(
                "Natural front/side angle",
                "Display on bust stand, hand, or wrist",
                "1–2 feet away",
                "Soft natural light",
                "Neutral skin/linen tone",
                "True size relative to wrist/neck/ear",
                "Blurry foreground or harsh flash",
                "Bracelet/earring shown on clean display stand for scale",
            ),
        },
        {
            "role": "alternate_angle",
            "title": "Clasp / Back View",
            "required": False,
            "guidance": _g(
                "Close-up back view",
                "Flip piece gently to show back & lock",
                "8–12 inches away",
                "Bright even daylight",
                "Matte neutral cloth",
                "Clasp, hook, meenakari back, or thread tie",
                "Out-of-focus lock mechanism",
                "Clear view of clasp and underside finish",
            ),
        },
        {
            "role": "product_details",
            "title": "Craftsmanship Detail",
            "required": True,
            "guidance": _g(
                "Macro close-up",
                "Rest hands/phone on stable support",
                "5–8 inches away",
                "Diffused window light",
                "Filled frame",
                "Stone setting, filigree, beadwork, or enamel",
                "Finger shadows over stones",
                "Sharp macro highlighting metalwork and stone setting",
            ),
        },
        {
            "role": "package_contents",
            "title": "Packaging or Included Items",
            "required": False,
            "guidance": _g(
                "45-degree top-down",
                "Lay jewellery beside its box/pouch",
                "12–18 inches away",
                "Bright even light",
                "Clean tabletop",
                "Exact box, pouch, and jewellery pieces included",
                "Extra props not shipped to buyer",
                "Jewellery neatly arranged beside gift box",
            ),
        },
    ],
    "Pottery and Ceramics": [
        {
            "role": "main_image",
            "title": "Main Product View",
            "required": True,
            "guidance": _g(
                "Eye-level straight-on",
                "Center pot/vase on flat neutral surface",
                "2–3 feet away",
                "Soft natural daylight from window",
                "Plain light wall or cloth",
                "Full height, rim, handles, and base",
                "Downward tilt making rim look distorted",
                "Eye-level front shot showing true silhouette",
            ),
        },
        {
            "role": "alternate_angle",
            "title": "Side / Back View",
            "required": True,
            "guidance": _g(
                "90-degree side or back angle",
                "Rotate piece to show painted motif on opposite side",
                "2–3 feet away",
                "Even diffused daylight",
                "Plain neutral backdrop",
                "Handle attachment and back glaze",
                "Glare spot on glossy ceramic",
                "Side/back view showing handle & motif wrap",
            ),
        },
        {
            "role": "product_details",
            "title": "Texture and Finish",
            "required": True,
            "guidance": _g(
                "Close-up detail shot",
                "Focus on glaze, brushwork, or terracotta grain",
                "8–12 inches away",
                "Soft angled daylight",
                "Surface fills frame",
                "Glaze crackle, hand-painted pattern, clay texture",
                "Flash reflection blowing out highlights",
                "Macro view of ceramic glaze and brushwork",
            ),
        },
        {
            "role": "lifestyle",
            "title": "Usage / Lifestyle View",
            "required": False,
            "guidance": _g(
                "Natural tabletop angle",
                "Place on clean table or kitchen counter",
                "3 feet away",
                "Warm natural daylight",
                "Clean minimal home surface",
                "Real-world size and everyday context",
                "Unrelated clutter",
                "Clean table setting showing natural scale",
            ),
        },
        {
            "role": "interior_view",
            "title": "Dimensions or Opening View",
            "required": False,
            "guidance": _g(
                "45-degree top-down angle",
                "Tilt camera down slightly into rim/opening",
                "1.5–2 feet away",
                "Bright overhead/window light illuminating interior",
                "Neutral surface",
                "Rim thickness, interior glaze, and depth",
                "Dark unlit interior shadow",
                "45-degree angle clearly showing rim and interior finish",
            ),
        },
    ],
}


def get_category_template_slots(category: str, count: int = 5) -> List[Dict[str, Any]]:
    """Return dynamic editable slot suggestions for a product category."""
    cat_key = category.strip()
    if cat_key not in CATEGORY_SLOT_TEMPLATES:
        # Map wooden crafts / paintings / accessories / other to closest rich defaults
        low = cat_key.lower()
        if "wood" in low or "decor" in low or "paint" in low or "art" in low:
            base = CATEGORY_SLOT_TEMPLATES["Home Decor"]
        elif "cloth" in low or "textile" in low:
            base = CATEGORY_SLOT_TEMPLATES["Clothing and Textiles"]
        elif "jewel" in low or "accessor" in low:
            base = CATEGORY_SLOT_TEMPLATES["Jewellery"]
        elif "pottery" in low or "ceramic" in low:
            base = CATEGORY_SLOT_TEMPLATES["Pottery and Ceramics"]
        else:
            base = CATEGORY_SLOT_TEMPLATES["Home Decor"]
    else:
        base = CATEGORY_SLOT_TEMPLATES[cat_key]

    clamped = max(1, min(10, int(count)))
    if clamped <= len(base):
        return [dict(item) for item in base[:clamped]]

    result = [dict(item) for item in base]
    while len(result) < clamped:
        idx = len(result) + 1
        result.append({
            "role": "alternate_angle",
            "title": f"Additional Angle {idx}",
            "required": False,
            "guidance": _g(
                "Alternate angle",
                "Capture another useful side or detail",
                "2 feet away",
                "Even natural daylight",
                "Clean neutral backdrop",
                "Additional craftsmanship or angle",
                "Blurry or poorly lit shot",
                "Clear supplementary product view",
            ),
        })
    return result
