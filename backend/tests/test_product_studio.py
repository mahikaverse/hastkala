"""End-to-end tests for HastKala AI Product Photography Studio backend."""

import io
import zipfile
from unittest.mock import patch

from fastapi.testclient import TestClient
from PIL import Image, ImageDraw

from app.main import app

client = TestClient(app)


def _make_sample_product_image(color=(160, 70, 40), size=(600, 600)) -> bytes:
    img = Image.new("RGB", size, (230, 225, 220))
    draw = ImageDraw.Draw(img)
    draw.rectangle([150, 140, 450, 480], fill=color)
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=90)
    return buf.getvalue()


def _fake_cutout(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    arr = bytearray(rgba.tobytes())
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            idx = (y * w + x) * 4
            if x < 120 or x > w - 120 or y < 120 or y > h - 120:
                arr[idx + 3] = 0
            else:
                arr[idx + 3] = 255
    return Image.frombytes("RGBA", (w, h), bytes(arr))


def test_presets_endpoint():
    r = client.get("/api/product-studio/presets")
    assert r.status_code == 200
    ids = [m["id"] for m in r.json()["marketplaces"]]
    assert {"amazon_india", "flipkart", "shopify", "generic_ecommerce"}.issubset(set(ids))


def test_full_multi_image_studio_workflow():
    headers = {"x-user-id": "artisan_test_1"}

    # 1. Multi-image upload (3 images)
    files = [
        ("files", ("front.jpg", _make_sample_product_image((150, 60, 35)), "image/jpeg")),
        ("files", ("inside.jpg", _make_sample_product_image((90, 80, 70)), "image/jpeg")),
        ("files", ("detail.jpg", _make_sample_product_image((120, 95, 50)), "image/jpeg")),
    ]
    r_up = client.post(
        "/api/product-studio/upload",
        files=files,
        data={"marketplace": "amazon_india", "category": "handbags"},
        headers=headers,
    )
    assert r_up.status_code == 200
    proj = r_up.json()["project"]
    proj_id = proj["id"]
    assert len(proj["images"]) == 3

    # User-level isolation check
    r_forbidden = client.get(f"/api/product-studio/projects/{proj_id}", headers={"x-user-id": "other_user"})
    assert r_forbidden.status_code == 403

    # 2. Analyze (fallback/mocked vision)
    with patch("app.product_studio.vision.settings.GROQ_API_KEY", ""):
        r_an = client.post("/api/product-studio/analyze", json={"project_id": proj_id}, headers=headers)
    assert r_an.status_code == 200
    assert len(r_an.json()["analysis"]["image_classifications"]) == 3

    # 3. Assign roles & verified user facts
    img_ids = [c["id"] for c in proj["images"]]
    r_assign = client.post(
        "/api/product-studio/assign-roles",
        json={
            "project_id": proj_id,
            "marketplace": "amazon_india",
            "assignments": [
                {"image_id": img_ids[0], "role": "main_image"},
                {"image_id": img_ids[1], "role": "interior_view"},
                {"image_id": img_ids[2], "role": "dimensions"},
            ],
            "verified_facts": {
                "product_name": "Handcrafted Leather Tote",
                "length_cm": 32,
                "width_cm": 12,
                "height_cm": 28,
                "weight_grams": 450,
                "package_contents": ["Leather Tote Bag", "Cotton Dust Cover"],
            },
        },
        headers=headers,
    )
    assert r_assign.status_code == 200

    # 4. Generate all cards (patch rembg cutout for fast deterministic unit test)
    with patch("app.product_studio.background_removal.remove_background_from_pil", side_effect=_fake_cutout):
        r_gen = client.post("/api/product-studio/generate", json={"project_id": proj_id}, headers=headers)
        assert r_gen.status_code == 200
        job_id = r_gen.json()["job"]["id"]
        r_job = client.get(f"/api/product-studio/jobs/{job_id}")
        assert r_job.status_code == 200

    r_proj = client.get(f"/api/product-studio/projects/{proj_id}", headers=headers)
    assert r_proj.status_code == 200
    updated_cards = r_proj.json()["project"]["images"]
    assert all(c["status"] == "ready" for c in updated_cards)
    main_card = updated_cards[0]
    assert main_card["validation_result"]["status"] == "ready_for_review"
    assert main_card["validation_result"]["has_hard_failures"] is False

    # 5. Individual edit + undo + redo
    with patch("app.product_studio.background_removal.remove_background_from_pil", side_effect=_fake_cutout):
        r_edit = client.post(
            f"/api/product-studio/images/{img_ids[0]}/edit?project_id={proj_id}",
            json={"action": "update", "coverage": 0.88},
            headers=headers,
        )
    assert r_edit.status_code == 200
    assert len(r_edit.json()["image"]["history"]) >= 3

    r_undo = client.post(
        f"/api/product-studio/images/{img_ids[0]}/edit?project_id={proj_id}",
        json={"action": "undo"},
        headers=headers,
    )
    assert r_undo.status_code == 200

    # 6. Add slot + Reorder + Export ZIP
    r_add = client.post(
        "/api/product-studio/images/add",
        json={"project_id": proj_id, "role": "package_contents", "source_image_id": img_ids[0]},
        headers=headers,
    )
    assert r_add.status_code == 200
    new_id = r_add.json()["image"]["id"]

    with patch("app.product_studio.background_removal.remove_background_from_pil", side_effect=_fake_cutout):
        r_edit_pkg = client.post(
            f"/api/product-studio/images/{new_id}/edit?project_id={proj_id}",
            json={"action": "update"},
            headers=headers,
        )
    assert r_edit_pkg.status_code == 200

    r_reorder = client.post(
        "/api/product-studio/images/reorder",
        json={"project_id": proj_id, "ordered_image_ids": [img_ids[0], img_ids[2], img_ids[1], new_id]},
        headers=headers,
    )
    assert r_reorder.status_code == 200

    r_zip = client.get(f"/api/product-studio/export/{proj_id}", headers=headers)
    assert r_zip.status_code == 200
    zf = zipfile.ZipFile(io.BytesIO(r_zip.content))
    names = zf.namelist()
    assert "Hastkala_Product_Export/01_Main_Image.jpg" in names
    assert "Hastkala_Product_Export/02_Dimensions.jpg" in names
    assert "Hastkala_Product_Export/03_Interior.jpg" in names
    assert "Hastkala_Product_Export/04_Package_Contents.jpg" in names
    assert "Hastkala_Product_Export/listing_metadata.json" in names
