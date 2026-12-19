import pytest
from fastapi.testclient import TestClient

from app.api import circular_exchange as ce_module
from app.api import circular_exchange_buyer as buyer_module
from app.api import circular_exchange_coordination as coord_module
from app.main import app


@pytest.fixture(autouse=True)
def reset_buyer_stores(tmp_path, monkeypatch):
    monkeypatch.setattr(ce_module, "LOCAL_STORE_FILE", tmp_path / "materials.json")
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    monkeypatch.setattr(coord_module, "LOCAL_REQUESTS_FILE", tmp_path / "requests.json")
    monkeypatch.setattr(coord_module, "LOCAL_EXCHANGES_FILE", tmp_path / "exchanges.json")
    monkeypatch.setattr(buyer_module, "_SAVED_GROUPS_FILE", tmp_path / "saved_groups.json")
    monkeypatch.setattr(buyer_module, "_CART_ITEMS_FILE", tmp_path / "cart.json")
    monkeypatch.setattr(buyer_module, "_BULK_REQUESTS_FILE", tmp_path / "bulk_reqs.json")
    monkeypatch.setattr(buyer_module, "_BULK_ITEMS_FILE", tmp_path / "bulk_items.json")
    monkeypatch.setattr(buyer_module, "_NEGOTIATIONS_FILE", tmp_path / "negotiations.json")
    yield
    app.dependency_overrides.clear()


client = TestClient(app)


def test_area_grouping_filters_saved_groups_and_multi_seller_bulk_cart(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    current_user = {"id": "seller-a"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    # Seller A: 100 kg Cotton Fabric in Andheri East 400069
    r1 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 100,
            "unit": "kg",
            "condition": "Clean",
            "location": "Andheri East, Mumbai",
            "locality": "Andheri East",
            "pincode": "400069",
            "colour_type": "Pure White",
            "colours": ["White"],
        },
    )
    assert r1.status_code == 201
    mat_a = r1.json()["material"]["id"]

    # Seller B: 120 kg Cotton Fabric in Andheri East 400069
    current_user["id"] = "seller-b"
    r2 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Cotton Fabric",
            "quantity": 120,
            "unit": "kg",
            "condition": "Clean",
            "location": "Andheri East, Mumbai",
            "locality": "Andheri East",
            "pincode": "400069",
            "colour_type": "Pure White",
            "colours": ["White"],
        },
    )
    assert r2.status_code == 201
    mat_b = r2.json()["material"]["id"]

    # Seller C: 30 metres Silk in Saki Naka 400072
    current_user["id"] = "seller-c"
    r3 = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Silk Fabric",
            "quantity": 30,
            "unit": "metres",
            "condition": "Clean",
            "location": "Saki Naka",
            "locality": "Saki Naka",
            "pincode": "400072",
            "colour_type": "Single Colour",
            "dominant_colour": "Red",
            "colours": ["Red"],
        },
    )
    assert r3.status_code == 201

    # Buyer discovers area groups (must be separate by PIN/locality)
    current_user["id"] = "bulk-buyer-1"
    groups_res = client.get("/api/circular-exchange/buyer/groups")
    assert groups_res.status_code == 200
    body = groups_res.json()
    assert body["total"] == 2
    assert body["dashboard"]["available_groups_count"] == 2
    assert body["dashboard"]["total_available_by_unit"]["kg"] == 220.0
    assert body["dashboard"]["total_available_by_unit"]["metres"] == 30.0

    andheri = next(g for g in body["groups"] if g["pincode"] == "400069")
    assert andheri["contributor_count"] == 2

    # Save area group
    save_res = client.post(
        "/api/circular-exchange/buyer/saved-groups",
        json={
            "group_key": andheri["group_key"],
            "locality": andheri["locality"],
            "pincode": andheri["pincode"],
        },
    )
    assert save_res.status_code == 201

    # Open area group detail
    detail_res = client.get(f"/api/circular-exchange/buyer/groups/{andheri['group_id']}")
    assert detail_res.status_code == 200
    assert detail_res.json()["group"]["is_saved"] is True
    assert detail_res.json()["total"] == 2

    # Add Seller A (50 kg) and Seller B (80 kg) to Bulk Cart
    c1 = client.post(
        "/api/circular-exchange/buyer/cart/items",
        json={"material_id": mat_a, "requested_quantity": 50},
    )
    assert c1.status_code == 201
    # Duplicate cart entry rejected
    dup = client.post(
        "/api/circular-exchange/buyer/cart/items",
        json={"material_id": mat_a, "requested_quantity": 10},
    )
    assert dup.status_code == 409

    c2 = client.post(
        "/api/circular-exchange/buyer/cart/items",
        json={"material_id": mat_b, "requested_quantity": 80},
    )
    assert c2.status_code == 201
    cart = c2.json()
    assert cart["total_items"] == 2
    assert cart["groups"][0]["combined_selected_quantity"] == 130.0

    # Submit Bulk Cart -> BR-001 + 2 independent child requests
    sub_res = client.post("/api/circular-exchange/buyer/cart/submit", json={})
    assert sub_res.status_code == 201
    bulk_req = sub_res.json()["requests"][0]
    assert bulk_req["reference_code"] == "BR-001"
    assert bulk_req["sellers_contacted_count"] == 2
    assert bulk_req["total_requested_quantity"] == 130.0

    # Seller A accepts independently; Seller B rejects independently
    item_a = next(i for i in bulk_req["items"] if i["seller_id"] == "seller-a")
    item_b = next(i for i in bulk_req["items"] if i["seller_id"] == "seller-b")

    current_user["id"] = "seller-a"
    acc_a = client.patch(f"/api/circular-exchange/requests/{item_a['request_id']}/accept")
    assert acc_a.status_code == 200

    current_user["id"] = "seller-b"
    rej_b = client.patch(f"/api/circular-exchange/requests/{item_b['request_id']}/reject")
    assert rej_b.status_code == 200

    # Buyer checks consolidated summary -> partially_fulfilled (50 accepted, 80 rejected)
    current_user["id"] = "bulk-buyer-1"
    summary_res = client.get(f"/api/circular-exchange/buyer/bulk-requests/{bulk_req['id']}")
    assert summary_res.status_code == 200
    summary = summary_res.json()
    assert summary["status"] == "partially_fulfilled"
    assert summary["total_accepted_quantity"] == 50.0
    assert summary["rejected_quantity"] == 80.0
    assert summary["remaining_quantity"] == 80.0


def test_buyer_negotiation_counteroffer_and_acceptance(monkeypatch):
    monkeypatch.setattr(ce_module, "_supabase_enabled", lambda: False)
    current_user = {"id": "seller-neg"}
    app.dependency_overrides[ce_module.get_current_artisan_id] = lambda: current_user["id"]

    mat_res = client.post(
        "/api/circular-exchange/materials",
        json={
            "material_category": "Denim",
            "quantity": 60,
            "unit": "kg",
            "condition": "Clean",
            "location": "Bhiwandi",
            "locality": "Bhiwandi",
            "pincode": "421302",
        },
    )
    assert mat_res.status_code == 201
    mat_id = mat_res.json()["material"]["id"]

    # Buyer initiates negotiation
    current_user["id"] = "buyer-neg"
    neg_res = client.post(
        "/api/circular-exchange/buyer/negotiations",
        json={
            "material_id": mat_id,
            "requested_quantity": 40,
            "proposed_price": 1200,
            "message": "Interested in 40 kg denim.",
        },
    )
    assert neg_res.status_code == 201
    neg_id = neg_res.json()["id"]

    # Seller counteroffers 35 kg at 1100
    current_user["id"] = "seller-neg"
    ctr_res = client.patch(
        f"/api/circular-exchange/buyer/negotiations/{neg_id}",
        json={"action": "counteroffer", "quantity": 35, "price": 1100},
    )
    assert ctr_res.status_code == 200
    assert ctr_res.json()["status"] == "countered"

    # Buyer accepts counteroffer -> exchange created & 35 kg reserved
    current_user["id"] = "buyer-neg"
    acc_res = client.patch(
        f"/api/circular-exchange/buyer/negotiations/{neg_id}",
        json={"action": "accept"},
    )
    assert acc_res.status_code == 200
    assert acc_res.json()["status"] == "accepted"
    assert acc_res.json()["exchange_id"] is not None
