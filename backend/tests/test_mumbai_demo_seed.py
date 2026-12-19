import pytest
from fastapi.testclient import TestClient

from app.api import circular_exchange as ce_module
from app.api import circular_exchange_buyer as buyer_module
from app.api import circular_exchange_coordination as coord_module
from app.main import app
from app.services.circular_demo_seed import (
    DEMO_ARTISAN_IDS,
    DEMO_BUYER_ID,
    get_demo_status,
    reset_mumbai_demo_data,
    seed_mumbai_demo_data,
)


@pytest.fixture(autouse=True)
def isolated_demo_stores(tmp_path, monkeypatch):
    monkeypatch.setattr(ce_module, "LOCAL_STORE_FILE", tmp_path / "circular_exchange_materials.json")
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    monkeypatch.setattr(coord_module, "LOCAL_REQUESTS_FILE", tmp_path / "circular_exchange_requests.json")
    monkeypatch.setattr(coord_module, "LOCAL_EXCHANGES_FILE", tmp_path / "circular_exchange_exchanges.json")
    monkeypatch.setattr(buyer_module, "_SAVED_GROUPS_FILE", tmp_path / "saved_groups.json")
    monkeypatch.setattr(buyer_module, "_CART_ITEMS_FILE", tmp_path / "cart.json")
    monkeypatch.setattr(buyer_module, "_BULK_REQUESTS_FILE", tmp_path / "bulk_reqs.json")
    monkeypatch.setattr(buyer_module, "_BULK_ITEMS_FILE", tmp_path / "bulk_items.json")
    monkeypatch.setattr(buyer_module, "_NEGOTIATIONS_FILE", tmp_path / "circular_exchange_negotiations.json")
    monkeypatch.setenv("CIRCULAR_DEMO_ENABLED", "true")
    yield tmp_path
    app.dependency_overrides.clear()


client = TestClient(app)


def test_seed_idempotency_reset_and_real_data_preservation(isolated_demo_stores, monkeypatch):
    tmp_path = isolated_demo_stores
    current_user = {"id": "real-artisan-1"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # Real user creates a material before seeding
    real_res = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 9,
            "unit": "kg",
            "condition": "Clean",
            "location": "Pune",
        },
    )
    assert real_res.status_code == 201
    assert real_res.json()["material"]["is_demo"] is False

    # Seed twice -> idempotent 32 demo materials + 1 real material preserved
    seed_mumbai_demo_data(data_dir=tmp_path)
    seed_mumbai_demo_data(data_dir=tmp_path)
    status_info = get_demo_status(data_dir=tmp_path)
    assert status_info["demo_materials"] == 32
    assert status_info["real_materials"] == 1

    # Real user's My Inventory only shows their 1 real material
    my_real = client.get("/api/circular-exchange/materials/my").json()
    assert my_real["total"] == 1
    assert my_real["materials"][0]["is_demo"] is False

    # Demo Artisan 01's My Inventory shows only their own demo materials
    current_user["id"] = DEMO_ARTISAN_IDS[0]
    my_demo = client.get("/api/circular-exchange/materials/my").json()
    assert my_demo["total"] > 0
    assert all(m["is_demo"] is True for m in my_demo["materials"])
    assert all(m["artisan_id"] == DEMO_ARTISAN_IDS[0] for m in my_demo["materials"])

    # Nearby Materials (even with GPS coords) groups all 10 Mumbai/MMR localities
    current_user["id"] = "real-artisan-1"
    nearby = client.get(
        "/api/circular-exchange/nearby",
        params={"lat": 19.0760, "lng": 72.8777, "radius_km": 10},
    ).json()
    pincodes = {g["pincode"] for g in nearby["groups"]}
    assert {
        "400017", "400069", "400072", "400070", "400051",
        "400063", "400064", "400078", "421302", "400601",
    }.issubset(pincodes)

    # Bulk Buyer groups & Cart work with demo listings
    buyer_groups = client.get("/api/circular-exchange/buyer/groups").json()
    assert buyer_groups["dashboard"]["available_groups_count"] >= 10
    dharavi_group = next(g for g in buyer_groups["groups"] if g["pincode"] == "400017")
    assert dharavi_group["is_demo"] is True

    # Material Pools exist and match seeded records
    pools = client.get("/api/circular-exchange/pools").json()
    assert pools["total"] > 0
    assert any(p["is_demo"] is True for p in pools["pools"])

    # Demo Buyer's Impact counts ONLY the 1 completed exchange (20 kg)
    current_user["id"] = DEMO_BUYER_ID
    impact = client.get("/api/circular-exchange/impact/my").json()
    assert impact["completed_exchanges"] == 1
    assert impact["has_demo_data"] is True
    assert impact["materials_reused"] == [{"unit": "kg", "total_quantity": 20.0}]

    # Disabling CIRCULAR_DEMO_ENABLED hides demo records without deleting them
    monkeypatch.setenv("CIRCULAR_DEMO_ENABLED", "false")
    current_user["id"] = "real-artisan-1"
    pools_disabled = client.get("/api/circular-exchange/pools").json()
    assert all(p["is_demo"] is False for p in pools_disabled["pools"])

    # Reset deletes ONLY demo records; real material stays intact
    reset_res = reset_mumbai_demo_data(data_dir=tmp_path)
    assert reset_res["materials"] == 32
    after_reset = get_demo_status(data_dir=tmp_path)
    assert after_reset["demo_materials"] == 0
    assert after_reset["real_materials"] == 1
