"""End-to-end tests for HastKala Smart Product Image Capture & Workflow Engine."""

import io
import zipfile
from unittest.mock import patch

from fastapi.testclient import TestClient
from PIL import Image, ImageDraw

from app.main import app

client = TestClient(app)


def _sharp_photo(size=(900, 900)) -> bytes:
    img = Image.new("RGB", size, (230, 225, 220))
    d = ImageDraw.Draw(img)
    d.rectangle([200, 180, 700, 720], fill=(120, 60, 35), outline=(30, 20, 15), width=6)
    for x in range(230, 680, 35):
        d.line([(x, 200), (x, 700)], fill=(200, 160, 110), width=4)
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=92)
    return buf.getvalue()


def _dark_lowres_photo() -> bytes:
    img = Image.new("RGB", (300, 300), (15, 15, 15))
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=80)
    return buf.getvalue()


def _fake_cutout(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    arr = bytearray(rgba.tobytes())
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            idx = (y * w + x) * 4
            if x < int(w * 0.2) or x > int(w * 0.8) or y < int(h * 0.2) or y > int(h * 0.8):
                arr[idx + 3] = 0
            else:
                arr[idx + 3] = 255
    return Image.frombytes("RGBA", (w, h), bytes(arr))


def test_category_templates_and_custom_workflow_reuse():
    headers = {"x-user-id": "wf_user_1"}
    r1 = client.post(
        "/api/image-workflow/create",
        json={"category": "Jewellery", "marketplace": "amazon_india", "preferred_count": 4},
        headers=headers,
    )
    assert r1.status_code == 200
    proj = r1.json()["project"]
    assert len(proj["slots"]) == 4
    assert proj["slots"][1]["title"] == "Worn / Scale View"

    # Save custom template & reuse
    r_tpl = client.post(
        "/api/image-workflow/templates",
        json={
            "name": "My Jewellery – Amazon India",
            "category": "Jewellery",
            "marketplace": "amazon_india",
            "project_id": proj["id"],
        },
        headers=headers,
    )
    assert r_tpl.status_code == 200
    tpl_id = r_tpl.json()["template"]["id"]

    r2 = client.post(
        "/api/image-workflow/create",
        json={"category": "Jewellery", "marketplace": "amazon_india", "template_id": tpl_id},
        headers=headers,
    )
    assert r2.status_code == 200
    assert len(r2.json()["project"]["slots"]) == 4


def test_capture_quality_process_validate_approve_export():
    headers = {"x-user-id": "wf_user_2"}
    r_cr = client.post(
        "/api/image-workflow/create",
        json={
            "category": "Home Decor",
            "marketplace": "amazon_india",
            "product_name": "Carved Brass Lamp",
            "preferred_count": 3,
        },
        headers=headers,
    )
    assert r_cr.status_code == 200
    proj = r_cr.json()["project"]
    pid = proj["id"]
    slots = proj["slots"]
    assert len(slots) == 3

    # Upload dark/low-res image -> quality check fails
    r_bad = client.post(
        "/api/image-workflow/upload",
        data={"project_id": pid, "slot_id": slots[0]["id"]},
        files={"file": ("bad.jpg", _dark_lowres_photo(), "image/jpeg")},
        headers=headers,
    )
    assert r_bad.status_code == 200
    assert r_bad.json()["quality_report"]["passed"] is False
    assert r_bad.json()["slot"]["status"] == "quality_check_failed"

    # Retake with sharp photo -> quality approved
    for s in slots:
        r_ok = client.post(
            "/api/image-workflow/upload",
            data={"project_id": pid, "slot_id": s["id"]},
            files={"file": ("good.jpg", _sharp_photo(), "image/jpeg")},
            headers=headers,
        )
        assert r_ok.status_code == 200
        assert r_ok.json()["quality_report"]["passed"] is True
        if s["sequence"] == 0:
            assert r_ok.json()["slot"]["status"] == "editing"
            assert r_ok.json()["slot"]["processed_url"]
        else:
            assert r_ok.json()["slot"]["status"] == "quality_approved"

    # Process slot 0 (main_image) + approve all
    with patch("app.product_studio.background_removal.remove_background_from_pil", side_effect=_fake_cutout):
        r_proc = client.post(
            "/api/image-workflow/process-image",
            json={"project_id": pid, "slot_id": slots[0]["id"], "action": "process"},
            headers=headers,
        )
    assert r_proc.status_code == 200
    assert r_proc.json()["slot"]["validation_report"]["has_hard_failures"] is False

    for s in slots:
        r_app = client.post(
            "/api/image-workflow/approve-image",
            json={"project_id": pid, "slot_id": s["id"]},
            headers=headers,
        )
        assert r_app.status_code == 200

    r_done = client.post(
        "/api/image-workflow/complete",
        json={"project_id": pid, "save_as_draft": False},
        headers=headers,
    )
    assert r_done.status_code == 200
    assert r_done.json()["marketplace_ready"] is True

    r_zip = client.get(f"/api/image-workflow/export/{pid}", headers=headers)
    assert r_zip.status_code == 200
    zf = zipfile.ZipFile(io.BytesIO(r_zip.content))
    assert "Hastkala_Image_Workflow/01_main_image.jpg" in zf.namelist()


def test_upload_batch_exceeds_five_images():
    headers = {"x-user-id": "wf_batch_user"}
    r_cr = client.post(
        "/api/image-workflow/create",
        json={"category": "Pottery and Ceramics", "marketplace": "amazon_india", "preferred_count": 3},
        headers=headers,
    )
    assert r_cr.status_code == 200
    pid = r_cr.json()["project"]["id"]

    files = [("files", (f"img_{i}.jpg", _sharp_photo(), "image/jpeg")) for i in range(6)]
    with patch("app.product_studio.background_removal.remove_background_from_pil", side_effect=_fake_cutout):
        r_batch = client.post(
            "/api/image-workflow/upload-batch",
            data={"project_id": pid, "auto_process": "true"},
            files=files,
            headers=headers,
        )
    assert r_batch.status_code == 200
    slots = r_batch.json()["project"]["slots"]
    assert len(slots) == 6
    assert all(s["original_url"] for s in slots)


def test_dimensions_facts_auto_apply_and_studio_templates():
    headers = {"x-user-id": "wf_dims_user"}
    r_cr = client.post(
        "/api/image-workflow/create",
        json={"category": "Home Decor", "marketplace": "amazon_india", "preferred_count": 2},
        headers=headers,
    )
    assert r_cr.status_code == 200
    pid = r_cr.json()["project"]["id"]

    r_facts = client.post(
        "/api/image-workflow/facts",
        json={
            "project_id": pid,
            "verified_facts": {"length_cm": 24, "width_cm": 15, "height_cm": 30, "dimension_unit": "cm"},
        },
        headers=headers,
    )
    assert r_facts.status_code == 200

    r_add = client.post(
        "/api/image-workflow/add-slot",
        json={"project_id": pid, "role": "dimensions", "title": "Product Dimensions"},
        headers=headers,
    )
    assert r_add.status_code == 200
    dim_slot_id = r_add.json()["slot"]["id"]

    with patch("app.product_studio.background_removal.remove_background_from_pil", side_effect=_fake_cutout):
        r_up = client.post(
            "/api/image-workflow/upload",
            data={"project_id": pid, "slot_id": dim_slot_id},
            files={"file": ("dim.jpg", _sharp_photo(), "image/jpeg")},
            headers=headers,
        )
        assert r_up.status_code == 200
        assert r_up.json()["slot"]["processed_url"]

        r_tpl = client.post(
            "/api/image-workflow/process-image",
            json={"project_id": pid, "slot_id": dim_slot_id, "background_mode": "marble_beauty"},
            headers=headers,
        )
        assert r_tpl.status_code == 200
        assert r_tpl.json()["slot"]["processed_url"]
