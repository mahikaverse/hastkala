"""Pillow-based deterministic infographic renderer for verified product facts."""

from __future__ import annotations

from typing import List, Optional
from PIL import Image, ImageDraw, ImageFont

from app.product_studio.background_removal import _tight_alpha_crop
from app.product_studio.schemas import VerifiedProductFacts


def _load_font(size: int, bold: bool = False) -> ImageFont.ImageFont:
    candidates = [
        "C:/Windows/Fonts/segoeui.ttf" if not bold else "C:/Windows/Fonts/segoeuib.ttf",
        "C:/Windows/Fonts/arial.ttf" if not bold else "C:/Windows/Fonts/arialbd.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
        if not bold
        else "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ]
    for path in candidates:
        try:
            return ImageFont.truetype(path, size=size)
        except Exception:
            continue
    return ImageFont.load_default()


def _draw_double_arrow(
    draw: ImageDraw.ImageDraw,
    p1: tuple[int, int],
    p2: tuple[int, int],
    color: tuple[int, int, int] = (30, 30, 30),
    width: int = 3,
    head: int = 10,
) -> None:
    draw.line([p1, p2], fill=color, width=width)
    x1, y1 = p1
    x2, y2 = p2
    if abs(x2 - x1) >= abs(y2 - y1):
        # Horizontal arrow
        draw.polygon([(x1, y1), (x1 + head, y1 - head // 2), (x1 + head, y1 + head // 2)], fill=color)
        draw.polygon([(x2, y2), (x2 - head, y2 - head // 2), (x2 - head, y2 + head // 2)], fill=color)
    else:
        # Vertical arrow
        draw.polygon([(x1, y1), (x1 - head // 2, y1 + head), (x1 + head // 2, y1 + head)], fill=color)
        draw.polygon([(x2, y2), (x2 - head // 2, y2 - head), (x2 + head // 2, y2 - head)], fill=color)


def render_dimensions_infographic(
    product_cutout: Image.Image,
    facts: VerifiedProductFacts,
    canvas_size: int = 1200,
) -> Image.Image:
    """
    Render clean dimension arrows and labels strictly from user-provided measurements.
    Never estimates dimensions from photographs.
    """
    has_any = any(v is not None for v in (facts.length_cm, facts.width_cm, facts.height_cm, facts.weight_grams))
    if not has_any:
        raise ValueError(
            "User-provided product dimensions are required before generating the Dimensions image. "
            "Dimensions are never estimated from photographs."
        )

    unit = facts.dimension_unit or "cm"
    canvas = Image.new("RGB", (canvas_size, canvas_size), (250, 250, 250))
    draw = ImageDraw.Draw(canvas)
    title_font = _load_font(34, bold=True)
    label_font = _load_font(26, bold=True)
    sub_font = _load_font(22, bold=False)

    # Header
    name = (facts.product_name or "Product Dimensions").strip()
    draw.text((64, 52), name, fill=(20, 20, 20), font=title_font)
    draw.text((64, 96), "Verified Product Measurements", fill=(105, 105, 105), font=sub_font)
    draw.line([(64, 138), (canvas_size - 64, 138)], fill=(225, 225, 225), width=2)

    # Place centered cutout inside measurement area
    cropped = _tight_alpha_crop(product_cutout.convert("RGBA"))
    box_w = int(canvas_size * 0.56)
    box_h = int(canvas_size * 0.52)
    scale = min(box_w / max(1, cropped.width), box_h / max(1, cropped.height))
    dw = max(1, int(round(cropped.width * scale)))
    dh = max(1, int(round(cropped.height * scale)))
    resized = cropped.resize((dw, dh), Image.LANCZOS)

    px = (canvas_size - dw) // 2 - 20
    py = 185 + (box_h - dh) // 2
    canvas.paste(resized, (px, py), resized.split()[3])

    # Width / Length arrow below product
    horiz_val = facts.width_cm if facts.width_cm is not None else facts.length_cm
    horiz_label = "Width" if facts.width_cm is not None else "Length"
    if horiz_val is not None:
        ay = py + dh + 38
        _draw_double_arrow(draw, (px, ay), (px + dw, ay))
        txt = f"{horiz_label}: {horiz_val:g} {unit}"
        tw = draw.textlength(txt, font=label_font)
        draw.text((px + (dw - tw) / 2, ay + 12), txt, fill=(20, 20, 20), font=label_font)

    # Height arrow to the right of product
    if facts.height_cm is not None:
        ax = px + dw + 38
        _draw_double_arrow(draw, (ax, py), (ax, py + dh))
        txt = f"Height: {facts.height_cm:g} {unit}"
        draw.text((ax + 14, py + dh // 2 - 14), txt, fill=(20, 20, 20), font=label_font)

    # Bottom verified spec pills
    specs: List[str] = []
    if facts.length_cm is not None:
        specs.append(f"L: {facts.length_cm:g} {unit}")
    if facts.width_cm is not None:
        specs.append(f"W: {facts.width_cm:g} {unit}")
    if facts.height_cm is not None:
        specs.append(f"H: {facts.height_cm:g} {unit}")
    if facts.weight_grams is not None:
        specs.append(f"Weight: {facts.weight_grams:g} g")

    bar_y = canvas_size - 130
    draw.rounded_rectangle([(64, bar_y), (canvas_size - 64, bar_y + 72)], radius=14, fill=(240, 240, 240), outline=(215, 215, 215), width=2)
    summary = "   |   ".join(specs)
    sw = draw.textlength(summary, font=label_font)
    draw.text(((canvas_size - sw) / 2, bar_y + 20), summary, fill=(20, 20, 20), font=label_font)
    return canvas


def render_list_infographic(
    product_cutout: Optional[Image.Image],
    title: str,
    subtitle: str,
    items: List[str],
    canvas_size: int = 1200,
) -> Image.Image:
    """Render clean white/grey card for Package Contents, Usage Instructions, or Benefits."""
    clean_items = [i.strip() for i in items if i and i.strip()]
    if not clean_items:
        raise ValueError(f"Verified items are required before generating '{title}'.")

    canvas = Image.new("RGB", (canvas_size, canvas_size), (255, 255, 255))
    draw = ImageDraw.Draw(canvas)
    title_font = _load_font(40, bold=True)
    sub_font = _load_font(24, bold=False)
    item_font = _load_font(28, bold=False)

    draw.text((72, 68), title, fill=(18, 18, 18), font=title_font)
    draw.text((72, 122), subtitle, fill=(110, 110, 110), font=sub_font)
    draw.line([(72, 170), (canvas_size - 72, 170)], fill=(230, 230, 230), width=2)

    left_x = 72
    if product_cutout is not None:
        cropped = _tight_alpha_crop(product_cutout.convert("RGBA"))
        thumb_box = 420
        sc = min(thumb_box / max(1, cropped.width), thumb_box / max(1, cropped.height))
        dw = max(1, int(round(cropped.width * sc)))
        dh = max(1, int(round(cropped.height * sc)))
        resized = cropped.resize((dw, dh), Image.LANCZOS)
        draw.rounded_rectangle([(72, 220), (532, 980)], radius=20, fill=(247, 247, 247), outline=(228, 228, 228), width=2)
        canvas.paste(resized, (72 + (460 - dw) // 2, 220 + (760 - dh) // 2), resized.split()[3])
        left_x = 576

    y = 230
    for idx, text in enumerate(clean_items[:7], start=1):
        card_right = canvas_size - 72
        draw.rounded_rectangle([(left_x, y), (card_right, y + 90)], radius=14, fill=(248, 248, 248), outline=(225, 225, 225), width=2)
        draw.ellipse([(left_x + 20, y + 25), (left_x + 60, y + 65)], fill=(25, 25, 25))
        num_str = str(idx)
        nw = draw.textlength(num_str, font=sub_font)
        draw.text((left_x + 40 - nw / 2, y + 31), num_str, fill=(255, 255, 255), font=sub_font)
        draw.text((left_x + 78, y + 29), text[:54], fill=(25, 25, 25), font=item_font)
        y += 108

    return canvas
