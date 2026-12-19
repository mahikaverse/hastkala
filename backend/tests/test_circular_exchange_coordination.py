"""Tests for Features 04, 05, and 06 of HastKala Circular Exchange."""

import pytest
from fastapi.testclient import TestClient

from app.api import circular_exchange as ce_module
from app.api import circular_exchange_coordination as coord_module
from app.main import app

client = TestClient(app)


@pytest.fixture(autouse=True)
def isolated_local_stores(tmp_path, monkeypatch):
    app.dependency_overrides.clear()
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    monkeypatch.setattr(coord_module, "_supabase_enabled", lambda: False)
    monkeypatch.setattr(ce_module, "LOCAL_STORE_FILE", tmp_path / "materials.json")
    monkeypatch.setattr(coord_module, "LOCAL_REQUESTS_FILE", tmp_path / "requests.json")
    monkeypatch.setattr(coord_module, "LOCAL_EXCHANGES_FILE", tmp_path / "exchanges.json")
    monkeypatch.setattr(ce_module, "UPLOADS_DIR", tmp_path / "uploads")
    (tmp_path / "uploads").mkdir(parents=True, exist_ok=True)
    yield
    app.dependency_overrides.clear()


def test_feature04_nearby_requests_and_oversell_protection():
    current_user = {"id": "provider-1"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # Provider 1 reports 10 kg Cotton Fabric in Andheri
    m1 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 10.0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Andheri, Mumbai",
            "description": "Unbleached cotton offcuts",
        },
    ).json()["material"]

    # Provider 1 checks nearby: own listing must be excluded
    assert client.get("/api/circular-exchange/nearby").json()["total"] == 0

    # Requester 1 checks nearby: sees Provider 1's listing
    current_user["id"] = "requester-1"
    nearby = client.get(
        "/api/circular-exchange/nearby",
        params={"material_category": "Cotton Fabric", "location": "Andheri"},
    )
    assert nearby.status_code == 200
    assert nearby.json()["total"] == 1
    assert nearby.json()["materials"][0]["id"] == m1["id"]

    # Public detail hides raw owner ID
    detail = client.get(f"/api/circular-exchange/materials/{m1['id']}")
    assert detail.status_code == 200
    assert detail.json()["is_owner"] is False
    assert detail.json()["artisan_id"] == "hidden"

    # Provider cannot request own listing
    current_user["id"] = "provider-1"
    self_req = client.post(
        "/api/circular-exchange/requests",
        json={"material_id": m1["id"], "requested_quantity": 2.0},
    )
    assert self_req.status_code == 400

    # Requester 1 requests 7 kg; Requester 2 requests 6 kg (both pending, stock NOT deducted yet)
    current_user["id"] = "requester-1"
    req1 = client.post(
        "/api/circular-exchange/requests",
        json={"material_id": m1["id"], "requested_quantity": 7.0, "message": "For quilts"},
    )
    assert req1.status_code == 201
    req1_id = req1.json()["request"]["id"]

    current_user["id"] = "requester-2"
    req2 = client.post(
        "/api/circular-exchange/requests",
        json={"material_id": m1["id"], "requested_quantity": 6.0},
    )
    assert req2.status_code == 201
    req2_id = req2.json()["request"]["id"]

    # Stock still 10 kg before acceptance
    current_user["id"] = "provider-1"
    assert client.get(f"/api/circular-exchange/materials/{m1['id']}").json()["available_quantity"] == 10.0

    # Provider accepts req1 (7 kg) -> available becomes 3, reserved becomes 7
    acc1 = client.patch(f"/api/circular-exchange/requests/{req1_id}/accept")
    assert acc1.status_code == 200
    assert acc1.json()["exchange_id"] is not None

    mat_after = client.get(f"/api/circular-exchange/materials/{m1['id']}").json()
    assert mat_after["available_quantity"] == 3.0
    assert mat_after["reserved_quantity"] == 7.0
    assert mat_after["status"] == "partially_available"

    # Provider tries to accept req2 (6 kg > 3 kg available) -> 409 Conflict (no oversell!)
    acc2 = client.patch(f"/api/circular-exchange/requests/{req2_id}/accept")
    assert acc2.status_code == 409

    # Requester 2 cancels pending req2
    current_user["id"] = "requester-2"
    can2 = client.patch(f"/api/circular-exchange/requests/{req2_id}/cancel")
    assert can2.status_code == 200
    assert can2.json()["request"]["status"] == "cancelled"


def test_feature05_and_06_exchange_lifecycle_inventory_dispute_and_impact():
    current_user = {"id": "provider-a"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # 1. Provider A reports 8 kg Silk Fabric
    mat = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Silk Fabric",
            "quantity": 8.0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Varanasi, UP",
        },
    ).json()["material"]

    # 2. Requester B requests 5 kg and Provider A accepts
    current_user["id"] = "requester-b"
    req_id = client.post(
        "/api/circular-exchange/requests",
        json={"material_id": mat["id"], "requested_quantity": 5.0},
    ).json()["request"]["id"]

    current_user["id"] = "provider-a"
    ex_id = client.patch(f"/api/circular-exchange/requests/{req_id}/accept").json()["exchange_id"]

    # Unrelated user cannot view exchange
    current_user["id"] = "outsider"
    assert client.get(f"/api/circular-exchange/exchanges/{ex_id}").status_code == 403

    # Requester cannot skip handover and confirm receipt early
    current_user["id"] = "requester-b"
    assert (
        client.patch(
            f"/api/circular-exchange/exchanges/{ex_id}/confirm-receipt",
            json={},
        ).status_code
        == 409
    )

    # Plan handover -> Mark handed over -> Confirm receipt (two-sided)
    current_user["id"] = "provider-a"
    plan_res = client.patch(
        f"/api/circular-exchange/exchanges/{ex_id}/handover",
        json={"action": "plan_handover", "note": "Meet at workshop at 4pm"},
    )
    assert plan_res.status_code == 200
    assert plan_res.json()["exchange"]["status"] == "handover_planned"

    handover_res = client.patch(
        f"/api/circular-exchange/exchanges/{ex_id}/handover",
        json={"action": "mark_handed_over"},
    )
    assert handover_res.status_code == 200
    assert handover_res.json()["exchange"]["status"] == "awaiting_confirmation"
    assert handover_res.json()["exchange"]["provider_confirmed_handover"] is True

    current_user["id"] = "requester-b"
    confirm_res = client.patch(
        f"/api/circular-exchange/exchanges/{ex_id}/confirm-receipt",
        json={"note": "Received in good condition"},
    )
    assert confirm_res.status_code == 200
    assert confirm_res.json()["exchange"]["status"] == "completed"
    assert confirm_res.json()["exchange"]["requester_confirmed_receipt"] is True

    # Duplicate confirmation must be idempotent and not deduct twice
    dup_res = client.patch(
        f"/api/circular-exchange/exchanges/{ex_id}/confirm-receipt",
        json={},
    )
    assert dup_res.status_code == 200

    # Verify inventory: 3 kg available, 0 kg reserved
    current_user["id"] = "provider-a"
    mat_now = client.get(f"/api/circular-exchange/materials/{mat['id']}").json()
    assert mat_now["available_quantity"] == 3.0
    assert mat_now["reserved_quantity"] == 0.0

    # 3. Second exchange (3 kg): cancelled before handover -> releases reserved quantity
    current_user["id"] = "requester-b"
    req2_id = client.post(
        "/api/circular-exchange/requests",
        json={"material_id": mat["id"], "requested_quantity": 3.0},
    ).json()["request"]["id"]
    current_user["id"] = "provider-a"
    ex2_id = client.patch(f"/api/circular-exchange/requests/{req2_id}/accept").json()["exchange_id"]
    assert client.get(f"/api/circular-exchange/materials/{mat['id']}").json()["available_quantity"] == 0.0

    can_ex2 = client.patch(
        f"/api/circular-exchange/exchanges/{ex2_id}/cancel",
        json={"reason": "Schedule conflict"},
    )
    assert can_ex2.status_code == 200
    assert can_ex2.json()["exchange"]["status"] == "cancelled"
    mat_released = client.get(f"/api/circular-exchange/materials/{mat['id']}").json()
    assert mat_released["available_quantity"] == 3.0
    assert mat_released["reserved_quantity"] == 0.0

    # 4. Third exchange: issue reported -> disputed, cannot confirm receipt
    current_user["id"] = "requester-b"
    req3_id = client.post(
        "/api/circular-exchange/requests",
        json={"material_id": mat["id"], "requested_quantity": 2.0},
    ).json()["request"]["id"]
    current_user["id"] = "provider-a"
    ex3_id = client.patch(f"/api/circular-exchange/requests/{req3_id}/accept").json()["exchange_id"]
    client.patch(
        f"/api/circular-exchange/exchanges/{ex3_id}/handover",
        json={"action": "mark_handed_over"},
    )
    current_user["id"] = "requester-b"
    issue_res = client.post(
        f"/api/circular-exchange/exchanges/{ex3_id}/report-issue",
        json={"description": "Quantity mismatch"},
    )
    assert issue_res.status_code == 200
    assert issue_res.json()["exchange"]["status"] == "disputed"
    assert (
        client.patch(
            f"/api/circular-exchange/exchanges/{ex3_id}/confirm-receipt",
            json={},
        ).status_code
        == 409
    )

    # 5. Feature 06 Impact: only the 1 completed exchange (5 kg) is counted
    current_user["id"] = "provider-a"
    imp_provider = client.get("/api/circular-exchange/impact/my").json()
    assert imp_provider["completed_exchanges"] == 1
    assert imp_provider["materials_shared"] == [{"unit": "kg", "total_quantity": 5.0}]
    assert imp_provider["materials_received"] == []

    current_user["id"] = "requester-b"
    imp_req = client.get("/api/circular-exchange/impact/my").json()
    assert imp_req["completed_exchanges"] == 1
    assert imp_req["materials_received"] == [{"unit": "kg", "total_quantity": 5.0}]
    assert imp_req["materials_shared"] == []

    # Platform impact requires admin role
    assert client.get("/api/circular-exchange/impact/platform").status_code in (401, 403)
    app.dependency_overrides[coord_module._require_admin_user] = lambda: "admin-1"
    plat = client.get("/api/circular-exchange/impact/platform")
    assert plat.status_code == 200
    assert plat.json()["total_completed_exchanges"] == 1
    assert plat.json()["participating_artisans"] == 2


def test_geospatial_nearby_radius_locality_pin_grouping_and_pagination():
    current_user = {"id": "geo-provider-1"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # Andheri East (19.1136, 72.8697) - PIN 400069
    r1 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 12.0,
            "unit": "kg",
            "condition": "Slightly Dirty",
            "location": "Andheri East, Mumbai",
            "latitude": 19.1136,
            "longitude": 72.8697,
            "locality": "Andheri East",
            "pincode": "400069",
            "city": "Mumbai",
            "state": "Maharashtra",
        },
    )
    assert r1.status_code == 201
    assert r1.json()["material"]["condition"] == "Slightly Dirty"

    # Marol (~1.8 km from Andheri East: 19.1197, 72.8850) - PIN 400059
    current_user["id"] = "geo-provider-2"
    r2 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Mixed Textile",
            "quantity": 15.0,
            "unit": "kg",
            "condition": "Mixed",
            "location": "Marol, Mumbai",
            "latitude": 19.1197,
            "longitude": 72.8850,
            "locality": "Marol",
            "pincode": "400059",
            "city": "Mumbai",
        },
    )
    assert r2.status_code == 201

    # Pune (~120 km away: 18.5204, 73.8567) - must be excluded within 10 km!
    current_user["id"] = "geo-provider-3"
    r3 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Denim",
            "quantity": 20.0,
            "unit": "kg",
            "condition": "Clean",
            "location": "Kothrud, Pune",
            "latitude": 18.5204,
            "longitude": 73.8567,
            "locality": "Kothrud",
            "pincode": "411038",
            "city": "Pune",
        },
    )
    assert r3.status_code == 201

    # Pagination check on /materials/my
    current_user["id"] = "geo-provider-1"
    my_page = client.get("/api/circular-exchange/materials/my", params={"limit": 1, "offset": 0})
    assert my_page.status_code == 200
    assert my_page.json()["total"] == 1
    assert my_page.json()["has_more"] is False

    # Buyer near Andheri East queries within 5 km
    current_user["id"] = "geo-buyer"
    nearby_res = client.get(
        "/api/circular-exchange/nearby",
        params={"lat": 19.1136, "lng": 72.8697, "radius_km": 5.0},
    )
    assert nearby_res.status_code == 200
    body = nearby_res.json()
    assert body["total"] == 2
    assert len(body["groups"]) == 2
    assert body["groups"][0]["locality"] == "Andheri East"
    assert body["groups"][0]["pincode"] == "400069"
    assert body["groups"][1]["locality"] == "Marol"
    assert body["groups"][1]["pincode"] == "400059"
    # Privacy: exact latitude/longitude must not be exposed in nearby response
    assert "19.1136" not in nearby_res.text
    assert "72.8697" not in nearby_res.text
