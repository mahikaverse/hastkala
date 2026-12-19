"""Tests for Feature 01: HastKala Circular Exchange - Quick Waste Reporting."""

import base64
import io
from unittest.mock import MagicMock, patch

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from app.api import circular_exchange as ce_module
from app.main import app

client = TestClient(app)


def _sample_image_base64() -> str:
    img = Image.new("RGB", (64, 64), (184, 78, 47))
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=85)
    return base64.b64encode(buf.getvalue()).decode("utf-8")


@pytest.fixture(autouse=True)
def reset_overrides_and_local_store(tmp_path, monkeypatch):
    app.dependency_overrides.clear()
    monkeypatch.setattr(ce_module, "LOCAL_STORE_FILE", tmp_path / "ce_materials.json")
    monkeypatch.setattr(ce_module, "UPLOADS_DIR", tmp_path / "uploads")
    (tmp_path / "uploads").mkdir(parents=True, exist_ok=True)
    yield
    app.dependency_overrides.clear()


def test_unauthenticated_requests_rejected():
    resp_post = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 2.5,
            "unit": "kg",
            "condition": "Clean",
            "location": "Jaipur, Rajasthan",
        },
    )
    assert resp_post.status_code == 401

    resp_get = client.get("/api/circular-exchange/materials/my")
    assert resp_get.status_code == 401


@pytest.mark.parametrize(
    "payload",
    [
        {
            "material_category": "Cotton Fabric",
            "quantity": 0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Jaipur",
        },
        {
            "material_category": "Cotton Fabric",
            "quantity": -3,
            "unit": "kg",
            "condition": "Clean",
            "location": "Jaipur",
        },
        {
            "material_category": "Cotton Fabric",
            "quantity": 5,
            "unit": "litres",
            "condition": "Clean",
            "location": "Jaipur",
        },
        {
            "material_category": "Plastic",
            "quantity": 5,
            "unit": "kg",
            "condition": "Clean",
            "location": "Jaipur",
        },
        {
            "material_category": "Denim",
            "quantity": 5,
            "unit": "kg",
            "condition": "Broken",
            "location": "Jaipur",
        },
        {
            "material_category": "Denim",
            "quantity": 5,
            "unit": "kg",
            "condition": "Clean",
            "location": "   ",
        },
    ],
)
def test_validation_rejects_invalid_material_payloads(payload):
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: "artisan-1"
    resp = client.post("/api/circular-exchange/materials", json=payload)
    assert resp.status_code == 422


def test_authenticated_submission_and_personal_inventory_isolation(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)

    current_user = {"id": "artisan-alpha"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # Artisan Alpha reports material without photo
    res_alpha = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 4.5,
            "unit": "kg",
            "condition": "Clean",
            "location": "Jaipur, Rajasthan",
            "description": "Block-print offcuts",
        },
    )
    assert res_alpha.status_code == 201
    body = res_alpha.json()
    assert body["success"] is True
    mat = body["material"]
    assert mat["artisan_id"] == "artisan-alpha"
    assert mat["material_category"] == "Cotton Fabric"
    assert mat["quantity"] == 4.5
    assert mat["available_quantity"] == 4.5
    assert mat["unit"] == "kg"
    assert mat["condition"] == "Clean"
    assert mat["location"] == "Jaipur, Rajasthan"
    assert mat["description"] == "Block-print offcuts"
    assert mat["image_url"] is None
    assert mat["status"] == "available"

    # Artisan Beta reports another material
    current_user["id"] = "artisan-beta"
    res_beta = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Silk Fabric",
            "quantity": 12,
            "unit": "metres",
            "condition": "Mixed",
            "location": "Varanasi, UP",
        },
    )
    assert res_beta.status_code == 201
    assert res_beta.json()["material"]["artisan_id"] == "artisan-beta"

    # Artisan Alpha fetches personal inventory: only Alpha's item is returned
    current_user["id"] = "artisan-alpha"
    inv_alpha = client.get("/api/circular-exchange/materials/my")
    assert inv_alpha.status_code == 200
    alpha_data = inv_alpha.json()
    assert alpha_data["total"] == 1
    assert len(alpha_data["materials"]) == 1
    assert alpha_data["materials"][0]["artisan_id"] == "artisan-alpha"
    assert alpha_data["materials"][0]["material_category"] == "Cotton Fabric"


def test_optional_image_upload_persistence(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: "artisan-img"

    res = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Yarn / Thread",
            "quantity": 300,
            "unit": "grams",
            "condition": "Clean",
            "location": "Kutch, Gujarat",
            "image_base64": _sample_image_base64(),
        },
    )
    assert res.status_code == 201
    mat = res.json()["material"]
    assert mat["image_url"] is not None
    assert "/uploads/ce_" in mat["image_url"]


def test_supabase_persistence_path(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: True)
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: "uuid-artisan-1"

    stored_rows = []

    class FakeTable:
        def insert(self, row):
            self._op = ("insert", row)
            return self

        def select(self, *_args):
            self._op = ("select",)
            return self

        def eq(self, field, value):
            self._filter = (field, value)
            return self

        def order(self, *_args, **_kwargs):
            return self

        def execute(self):
            resp = MagicMock()
            if self._op[0] == "insert":
                stored_rows.append(self._op[1])
                resp.data = [self._op[1]]
            else:
                field, value = self._filter
                resp.data = [r for r in stored_rows if r.get(field) == value]
            return resp

    fake_sb = MagicMock()
    fake_sb.table.return_value = FakeTable()

    with patch.object(ce_module, "get_supabase", return_value=fake_sb):
        post_res = client.post(
            "/api/circular-exchange/materials",
            json={
                "material_category": "Denim",
                "quantity": 10,
                "unit": "pieces",
                "condition": "Damaged",
                "location": "Ahmedabad, Gujarat",
            },
        )
        assert post_res.status_code == 201
        assert post_res.json()["material"]["artisan_id"] == "uuid-artisan-1"

        get_res = client.get("/api/circular-exchange/materials/my")
        assert get_res.status_code == 200
        assert get_res.json()["total"] == 1
        assert get_res.json()["materials"][0]["material_category"] == "Denim"


def test_feature02_detail_ownership_update_and_delete(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    current_user = {"id": "artisan-owner"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # Create material
    create_res = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 10.0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Jaipur, Rajasthan",
            "description": "Initial note",
        },
    )
    assert create_res.status_code == 201
    mat_id = create_res.json()["material"]["id"]
    assert create_res.json()["material"]["original_quantity"] == 10.0

    # Owner can view detail
    detail_res = client.get(f"/api/circular-exchange/materials/{mat_id}")
    assert detail_res.status_code == 200
    assert detail_res.json()["description"] == "Initial note"

    # Another artisan sees public-safe discovery view, but cannot update or delete
    current_user["id"] = "artisan-other"
    other_get = client.get(f"/api/circular-exchange/materials/{mat_id}")
    assert other_get.status_code == 200
    assert other_get.json()["is_owner"] is False
    assert other_get.json()["artisan_id"] == "hidden"
    assert (
        client.patch(
            f"/api/circular-exchange/materials/{mat_id}",
            json={"description": "Hacked"},
        ).status_code
        == 403
    )
    assert client.delete(f"/api/circular-exchange/materials/{mat_id}").status_code == 403

    # Back to owner: reject available_quantity > original_quantity
    current_user["id"] = "artisan-owner"
    bad_qty = client.patch(
        f"/api/circular-exchange/materials/{mat_id}",
        json={"available_quantity": 12.0},
    )
    assert bad_qty.status_code == 422

    # Partial quantity update -> partially_available
    partial_res = client.patch(
        f"/api/circular-exchange/materials/{mat_id}",
        json={"available_quantity": 4.0, "description": "Updated note"},
    )
    assert partial_res.status_code == 200
    p_mat = partial_res.json()["material"]
    assert p_mat["available_quantity"] == 4.0
    assert p_mat["original_quantity"] == 10.0
    assert p_mat["status"] == "partially_available"
    assert p_mat["description"] == "Updated note"

    # Mark unavailable
    unavail_res = client.patch(
        f"/api/circular-exchange/materials/{mat_id}",
        json={"status": "unavailable"},
    )
    assert unavail_res.status_code == 200
    assert unavail_res.json()["material"]["status"] == "unavailable"

    # Mark fully_used -> available_quantity becomes 0
    used_res = client.patch(
        f"/api/circular-exchange/materials/{mat_id}",
        json={"status": "fully_used"},
    )
    assert used_res.status_code == 200
    assert used_res.json()["material"]["status"] == "fully_used"
    assert used_res.json()["material"]["available_quantity"] == 0.0

    # Cannot mark available when available_quantity is 0
    bad_avail = client.patch(
        f"/api/circular-exchange/materials/{mat_id}",
        json={"status": "available"},
    )
    assert bad_avail.status_code == 422

    # Delete allowed when not reserved/claimed
    del_res = client.delete(f"/api/circular-exchange/materials/{mat_id}")
    assert del_res.status_code == 200
    assert client.get(f"/api/circular-exchange/materials/{mat_id}").status_code == 404


def test_translate_description_to_english(monkeypatch):
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: "artisan-tr"
    monkeypatch.setattr(ce_module.settings, "GROQ_API_KEY", "test-key")

    fake_resp = MagicMock()
    fake_resp.status_code = 200
    fake_resp.json.return_value = {
        "choices": [
            {"message": {"content": "White and indigo cotton block-print fabric scraps"}}
        ]
    }
    fake_client = MagicMock()
    fake_client.__enter__.return_value = fake_client
    fake_client.post.return_value = fake_resp

    with patch.object(ce_module.httpx, "Client", return_value=fake_client):
        res = client.post(
            "/api/circular-exchange/translate-description",
            json={"text": "Safed aur neele rang ke cotton block print ke tukde hain"},
        )
        assert res.status_code == 200
        assert res.json()["translated_text"] == "White and indigo cotton block-print fabric scraps"


def test_feature02_delete_blocked_when_reserved(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: "artisan-res"

    create_res = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Silk Fabric",
            "quantity": 6.0,
            "unit": "metres",
            "condition": "Clean",
            "location": "Varanasi",
        },
    )
    mat_id = create_res.json()["material"]["id"]

    # Simulate active reservation in store
    ce_module._update_material_record(mat_id, {"status": "reserved"})

    del_res = client.delete(f"/api/circular-exchange/materials/{mat_id}")
    assert del_res.status_code == 409


def test_feature03_material_pooling_aggregation_filters_privacy(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)

    # Unauthenticated pool access rejected
    assert client.get("/api/circular-exchange/pools").status_code == 401

    current_user = {"id": "artisan-1"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # Artisan 1: Cotton Fabric, Dharavi, Clean, 2 kg
    r1 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 2.0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Dharavi, Mumbai",
        },
    )
    assert r1.status_code == 201
    mat1_id = r1.json()["material"]["id"]

    # Artisan 2: Cotton Fabric, Dharavi, Clean, 3 kg
    current_user["id"] = "artisan-2"
    r2 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 3.0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Dharavi",
        },
    )
    assert r2.status_code == 201

    # Artisan 3: Cotton Fabric, Dharavi, Clean, 5 kg
    current_user["id"] = "artisan-3"
    r3 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 5.0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Dharavi, Mumbai",
        },
    )
    assert r3.status_code == 201

    # Artisan 3 also reports Cotton Fabric in metres (must stay separate unit)
    r4 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 12.0,
            "unit": "metres",
            "condition": "Clean",
            "location": "Dharavi",
        },
    )
    assert r4.status_code == 201

    # Artisan 3 also reports Denim in Andheri
    r5 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Denim",
            "quantity": 8.0,
            "unit": "kg",
            "condition": "Mixed",
            "location": "Andheri, Mumbai",
        },
    )
    assert r5.status_code == 201

    # Fetch all pools
    pools_res = client.get("/api/circular-exchange/pools")
    assert pools_res.status_code == 200
    pools = pools_res.json()["pools"]
    assert len(pools) == 3

    cotton_kg_pool = next(
        p for p in pools if p["material_category"] == "Cotton Fabric" and p["unit"] == "kg"
    )
    assert cotton_kg_pool["area"] == "Dharavi"
    assert cotton_kg_pool["total_available_quantity"] == 10.0
    assert cotton_kg_pool["contributor_count"] == 3
    assert cotton_kg_pool["listing_count"] == 3
    assert cotton_kg_pool["condition_distribution"] == {"Clean": 3}

    # Pool detail & privacy check
    detail_res = client.get(f"/api/circular-exchange/pools/{cotton_kg_pool['pool_id']}")
    assert detail_res.status_code == 200
    detail_body = detail_res.json()
    assert len(detail_body["contributors"]) == 3
    labels = {c["contributor_label"] for c in detail_body["contributors"]}
    assert labels == {"Artisan A", "Artisan B", "Artisan C"}
    raw_text = detail_res.text
    assert "artisan-1" not in raw_text
    assert "artisan-2" not in raw_text
    assert "artisan-3" not in raw_text

    # Filters work
    denim_res = client.get("/api/circular-exchange/pools", params={"material_category": "Denim"})
    assert denim_res.status_code == 200
    assert denim_res.json()["total"] == 1
    assert denim_res.json()["pools"][0]["area"] == "Andheri"

    metres_res = client.get("/api/circular-exchange/pools", params={"unit": "metres"})
    assert metres_res.status_code == 200
    assert metres_res.json()["total"] == 1
    assert metres_res.json()["pools"][0]["total_available_quantity"] == 12.0

    # Mark Artisan 1's material unavailable -> pool updates dynamically
    current_user["id"] = "artisan-1"
    upd_res = client.patch(
        f"/api/circular-exchange/materials/{mat1_id}",
        json={"status": "unavailable"},
    )
    assert upd_res.status_code == 200

    updated_pools = client.get(
        "/api/circular-exchange/pools",
        params={"material_category": "Cotton Fabric", "unit": "kg"},
    ).json()["pools"]
    assert updated_pools[0]["total_available_quantity"] == 8.0
    assert updated_pools[0]["contributor_count"] == 2


def test_fabric_colour_submission_editing_pools_and_nearby_filters(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    current_user = {"id": "artisan-colour-1"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # 1. Pure White must remain distinct
    pw_res = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 6,
            "unit": "kg",
            "condition": "Clean",
            "location": "Andheri East",
            "colour_type": "Pure White",
            "colours": ["White"],
        },
    )
    assert pw_res.status_code == 201
    pw_mat = pw_res.json()["material"]
    assert pw_mat["colour_type"] == "Pure White"
    assert pw_mat["dominant_colour"] == "Pure White"
    assert pw_mat["colours"] == ["Pure White"]

    # 2. Multiple Colours / Mixed in same category, location, condition, unit
    mix_res = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 4,
            "unit": "kg",
            "condition": "Clean",
            "location": "Andheri East",
            "colour_type": "Multiple Colours / Mixed",
            "colours": ["Red", "Blue", "Yellow"],
        },
    )
    assert mix_res.status_code == 201
    mix_id = mix_res.json()["material"]["id"]

    # 3. Pools must NOT combine Pure White and Multiple Colours into one pool
    pools = client.get(
        "/api/circular-exchange/pools",
        params={"material_category": "Cotton Fabric", "unit": "kg"},
    ).json()["pools"]
    assert len(pools) == 2

    # Pool colour filter
    red_pools = client.get(
        "/api/circular-exchange/pools",
        params={"colour": "Red"},
    ).json()["pools"]
    assert len(red_pools) == 1
    assert red_pools[0]["colour_type"] == "Multiple Colours / Mixed"

    # Nearby colour filter (from another artisan)
    current_user["id"] = "artisan-buyer"
    nearby_pw = client.get(
        "/api/circular-exchange/nearby",
        params={"colour_type": "Pure White"},
    ).json()["materials"]
    assert len(nearby_pw) == 1
    assert nearby_pw[0]["colour_type"] == "Pure White"

    # Owner can edit colour
    current_user["id"] = "artisan-colour-1"
    edit_res = client.patch(
        f"/api/circular-exchange/materials/{mix_id}",
        json={
            "colour_type": "Printed / Patterned",
            "background_colour": "Blue",
            "colours": ["Blue", "Yellow"],
        },
    )
    assert edit_res.status_code == 200
    edited = edit_res.json()["material"]
    assert edited["colour_type"] == "Printed / Patterned"
    assert edited["background_colour"] == "Blue"
    assert "Yellow" in edited["colours"]


