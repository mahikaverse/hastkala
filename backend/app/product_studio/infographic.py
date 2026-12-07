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


def _parse_hex_rgb(val: Optional[str], fallback: tuple[int, int, int]) -> tuple[int, int, int]:
    if not val:
        return fallback
    s = str(val).strip().lstrip("#")
    if len(s) == 8:
        s = s[2:]
    if len(s) == 6:
        try:
            return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))
        except Exception:
            pass
    return fallback


def render_dimensions_infographic(
    product_cutout: Image.Image,
    facts: VerifiedProductFacts,
    canvas_size: int = 1200,
    style: Optional[dict] = None,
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

    st = style or {}
    arrow_thickness = max(3, min(14, int(round(float(st.get("arrow_thickness", 5))))))
    arrow_len_factor = max(0.5, min(1.0, float(st.get("arrow_length", 1.0))))
    arrow_pos = str(st.get("arrow_position", "outside"))
    arrow_color = _parse_hex_rgb(st.get("arrow_color"), (30, 30, 30))
    font_size = max(18, min(56, int(round(float(st.get("font_size", 34))))))
    font_bold = str(st.get("font_weight", "bold")).lower() == "bold"
    font_color = _parse_hex_rgb(st.get("font_color"), (20, 20, 20))
    label_pos = str(st.get("label_position", "center"))
    show_label_bg = bool(st.get("show_label_bg", True))
    label_bg_color = _parse_hex_rgb(st.get("label_bg_color"), (255, 255, 255))

    unit = facts.dimension_unit or "cm"
    canvas = Image.new("RGB", (canvas_size, canvas_size), (255, 255, 255))
    draw = ImageDraw.Draw(canvas)
    title_font = _load_font(42, bold=True)
    label_font = _load_font(font_size, bold=font_bold)
    sub_font = _load_font(25, bold=False)

    # Header
    prod_name = (facts.product_name or "").strip()
    subtitle = f"{prod_name} · Verified Measurements" if prod_name else "Verified Product Measurements"
    draw.text((64, 42), "Product Dimensions", fill=(20, 20, 20), font=title_font)
    draw.text((64, 96), subtitle, fill=(95, 95, 95), font=sub_font)
    draw.line([(64, 138), (canvas_size - 64, 138)], fill=(228, 228, 228), width=2)

    # Dynamic No-Overlap Safe Zone reserves space for L (top), W (bottom), and H (right)
    safe_margin = max(24, int(round(canvas_size * 0.025)))
    h_text = f"H: {facts.height_cm:g} {unit}" if facts.height_cm is not None else ""
    h_label_w = draw.textlength(h_text, font=label_font) + 28 if h_text else 0
    right_reserve = max(84, int(round(h_label_w)) + safe_margin + 28) if facts.height_cm is not None else 64
    left_reserve = 64
    top_reserve = 154 + (font_size + safe_margin + 26 if facts.length_cm is not None else 12)
    bottom_reserve = 152 + (font_size + safe_margin + 26 if facts.width_cm is not None else 12)

    cropped = _tight_alpha_crop(product_cutout.convert("RGBA"))
    box_w = max(120, canvas_size - left_reserve - right_reserve)
    box_h = max(120, canvas_size - top_reserve - bottom_reserve)
    scale = min(box_w / max(1, cropped.width), box_h / max(1, cropped.height))
    dw = max(1, int(round(cropped.width * scale)))
    dh = max(1, int(round(cropped.height * scale)))
    resized = cropped.resize((dw, dh), Image.LANCZOS)

    # Center horizontally when space permits, otherwise shift left just enough for H label safe zone
    px = max(left_reserve, min((canvas_size - dw) // 2, canvas_size - right_reserve - dw))
    py = top_reserve + (box_h - dh) // 2
    canvas.paste(resized, (px, py), resized.split()[3])

    is_inside = arrow_pos == "inside"
    gap = -24 if is_inside else (max(safe_margin, 20) if arrow_pos == "compact" else max(safe_margin + 12, 38))
    head = max(10, arrow_thickness * 3)

    def _draw_label(txt: str, cx: float, cy: float, side: str = "none") -> None:
        tw = draw.textlength(txt, font=label_font)
        th = font_size + 6
        ly = cy - th - 12 if label_pos == "above" else cy - th // 2
        lx = cx - tw / 2
        if not is_inside:
            if side == "right":
                lx = max(lx, px + dw + safe_margin)
            elif side == "top":
                ly = min(ly, py - safe_margin - th - 4)
            elif side == "bottom":
                ly = max(ly, py + dh + safe_margin)
        lx = max(16.0, min(lx, canvas_size - tw - 16.0))
        ly = max(144.0, min(ly, canvas_size - 150.0 - th))
        if show_label_bg:
            draw.rounded_rectangle(
                [(lx - 10, ly - 4), (lx + tw + 10, ly + th + 4)],
                radius=8,
                fill=label_bg_color,
                outline=arrow_color,
                width=1,
            )
        draw.text((lx, ly), txt, fill=font_color, font=label_font)

    # Width arrow below product
    if facts.width_cm is not None:
        ay = min(canvas_size - 165, py + dh + gap) if not is_inside else py + dh + gap
        span = int(dw * arrow_len_factor)
        x1 = px + (dw - span) // 2
        x2 = x1 + span
        _draw_double_arrow(draw, (x1, ay), (x2, ay), color=arrow_color, width=arrow_thickness, head=head)
        _draw_label(f"W: {facts.width_cm:g} {unit}", (x1 + x2) / 2, ay, side="bottom")

    # Length/Depth arrow above product
    if facts.length_cm is not None:
        ay = max(152, py - gap) if not is_inside else py - gap
        span = int(dw * arrow_len_factor * 0.85)
        x1 = px + (dw - span) // 2
        x2 = x1 + span
        _draw_double_arrow(draw, (x1, ay), (x2, ay), color=arrow_color, width=arrow_thickness, head=head)
        _draw_label(f"L: {facts.length_cm:g} {unit}", (x1 + x2) / 2, ay, side="top")

    # Height arrow to the right of product
    if facts.height_cm is not None:
        ax = min(canvas_size - max(48, int(h_label_w // 2) + 24), px + dw + gap) if not is_inside else px + dw + gap
        span = int(dh * arrow_len_factor)
        y1 = py + (dh - span) // 2
        y2 = y1 + span
        _draw_double_arrow(draw, (ax, y1), (ax, y2), color=arrow_color, width=arrow_thickness, head=head)
        _draw_label(f"H: {facts.height_cm:g} {unit}", ax, (y1 + y2) / 2, side="right")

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

    bar_y = canvas_size - 134
    draw.rounded_rectangle([(56, bar_y), (canvas_size - 56, bar_y + 88)], radius=16, fill=(244, 244, 246), outline=(210, 210, 210), width=2)
    summary = "   |   ".join(specs)
    pill_font = _load_font(28, bold=True)
    sw = draw.textlength(summary, font=pill_font)
    draw.text(((canvas_size - sw) / 2, bar_y + 28), summary, fill=(20, 20, 20), font=pill_font)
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


def _paste_fit(canvas: Image.Image, img: Image.Image, box: tuple[int, int, int, int]) -> None:
    x1, y1, x2, y2 = box
    bw, bh = max(1, x2 - x1), max(1, y2 - y1)
    rgba = _tight_alpha_crop(img.convert("RGBA")) if img.mode == "RGBA" else img.convert("RGBA")
    sc = min(bw / max(1, rgba.width), bh / max(1, rgba.height))
    dw = max(1, int(round(rgba.width * sc)))
    dh = max(1, int(round(rgba.height * sc)))
    resized = rgba.resize((dw, dh), Image.LANCZOS)
    canvas.paste(resized, (x1 + (bw - dw) // 2, y1 + (bh - dh) // 2), resized.split()[3])


def render_free_gifts_infographic(
    main_cutout: Optional[Image.Image],
    items: List[dict],
    item_images: dict[str, Image.Image],
    layout: str = "main_with_accessories",
    selected_index: int = 0,
    bg_hex: str = "#FFFFFF",
    canvas_size: int = 1200,
) -> Image.Image:
    """
    Render What's Included / Free Gifts infographic strictly from seller-added items.
    Supports: main_with_accessories, individual_gift, all_arranged, accessory_closeup.
    """
    bg_rgb = _parse_hex_rgb(bg_hex, (255, 255, 255))
    canvas = Image.new("RGB", (canvas_size, canvas_size), bg_rgb)
    draw = ImageDraw.Draw(canvas)
    title_font = _load_font(42, bold=True)
    badge_font = _load_font(20, bold=True)
    name_font = _load_font(28, bold=True)
    label_font = _load_font(22, bold=False)

    header = "FREE GIFT INCLUDED" if layout == "individual_gift" else "WHAT'S IN THE BOX"
    tw = draw.textlength(header, font=title_font)
    draw.text(((canvas_size - tw) / 2, 44), header, fill=(25, 25, 25), font=title_font)
    draw.line([(64, 112), (canvas_size - 64, 112)], fill=(228, 228, 228), width=2)

    if layout in ("individual_gift", "accessory_closeup") and items:
        idx = max(0, min(len(items) - 1, int(selected_index)))
        it = items[idx]
        im = item_images.get(str(it.get("id", "")))
        if im is not None:
            _paste_fit(canvas, im, (140, 150, canvas_size - 140, canvas_size - 220))
        is_gift = bool(it.get("is_free_gift", False))
        badge = "FREE GIFT" if is_gift else "INCLUDED ACCESSORY"
        bcol = (225, 29, 72) if is_gift else (75, 85, 99)
        bw = draw.textlength(badge, font=badge_font)
        draw.text(((canvas_size - bw) / 2, canvas_size - 170), badge, fill=bcol, font=badge_font)
        title = str(it.get("name") or "Accessory").strip()
        lbl = str(it.get("label") or "").strip()
        full = f"{title} ({lbl})" if lbl else title
        nw = draw.textlength(full, font=name_font)
        draw.text(((canvas_size - nw) / 2, canvas_size - 130), full, fill=(20, 20, 20), font=name_font)
        return canvas

    if layout == "all_arranged" and items:
        visible = items[:6]
        cols = 1 if len(visible) <= 1 else 2
        rows = max(1, (len(visible) + cols - 1) // cols)
        cell_w = (canvas_size - 120) // cols
        cell_h = (canvas_size - 170) // rows
        for i, it in enumerate(visible):
            r, c = i // cols, i % cols
            x1 = 60 + c * cell_w + 12
            y1 = 140 + r * cell_h + 12
            x2 = 60 + (c + 1) * cell_w - 12
            y2 = 140 + (r + 1) * cell_h - 12
            is_gift = bool(it.get("is_free_gift", False))
            outline = (225, 29, 72) if is_gift else (215, 215, 215)
            draw.rounded_rectangle([(x1, y1), (x2, y2)], radius=18, fill=(248, 249, 250), outline=outline, width=3 if is_gift else 2)
            im = item_images.get(str(it.get("id", "")))
            if im is not None:
                _paste_fit(canvas, im, (x1 + 18, y1 + 18, x2 - 18, y2 - 92))
            badge = "FREE GIFT" if is_gift else "INCLUDED"
            bcol = (225, 29, 72) if is_gift else (75, 85, 99)
            draw.text((x1 + 20, y2 - 80), badge, fill=bcol, font=badge_font)
            name = str(it.get("name") or "Accessory")[:28]
            draw.text((x1 + 20, y2 - 50), name, fill=(20, 20, 20), font=name_font)
        return canvas

    # Default: main_with_accessories
    if main_cutout is not None:
        _paste_fit(canvas, main_cutout, (56, 150, 600, canvas_size - 70))

    visible = items[:4]
    if visible:
        slot_h = (canvas_size - 220) // len(visible)
        for i, it in enumerate(visible):
            y1 = 150 + i * slot_h + 10
            y2 = 150 + (i + 1) * slot_h - 10
            x1, x2 = 628, canvas_size - 56
            is_gift = bool(it.get("is_free_gift", False))
            outline = (225, 29, 72) if is_gift else (215, 215, 215)
            draw.rounded_rectangle([(x1, y1), (x2, y2)], radius=18, fill=(248, 249, 250), outline=outline, width=3 if is_gift else 2)
            thumb_sz = min(150, (y2 - y1) - 24)
            im = item_images.get(str(it.get("id", "")))
            if im is not None:
                _paste_fit(canvas, im, (x1 + 14, y1 + 12, x1 + 14 + thumb_sz, y2 - 12))
            tx = x1 + thumb_sz + 28
            badge = "FREE GIFT" if is_gift else "INCLUDED"
            bcol = (225, 29, 72) if is_gift else (75, 85, 99)
            draw.text((tx, y1 + 22), badge, fill=bcol, font=badge_font)
            draw.text((tx, y1 + 52), str(it.get("name") or "Accessory")[:24], fill=(20, 20, 20), font=name_font)
            lbl = str(it.get("label") or "").strip()
            if lbl:
                draw.text((tx, y1 + 88), lbl[:28], fill=(95, 95, 95), font=label_font)

    return canvas
