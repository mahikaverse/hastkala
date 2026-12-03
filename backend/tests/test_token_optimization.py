import json
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

from fastapi.testclient import TestClient

from app.ai.catalog_extractor import (
    extract_consolidated_product_details,
    extract_step1_product_details,
    extract_step2_quantity_details,
)
from app.ai.marketing import generate_marketing_message
from app.ai.token_tracker import get_usage_summary, record_groq_usage, reset_usage
from app.main import app


SAMPLE_20_LISTINGS = [
    ("Handmade terracotta clay vase brown color 12 inch 50 pieces Jaipur", "Pottery & Ceramics", "Handmade"),
    ("Bamboo ki tokri natural brown 10 inch 100 piece har hafte Assam", "Wood & Craft", "Handmade"),
    ("Blue pottery dinner plate set cobalt blue ceramic 20 pieces Jaipur", "Pottery & Ceramics", "Handmade"),
    ("Kundan gold plated necklace jewellery bridal set 15 pieces Udaipur", "Jewellery", "Handmade"),
    ("Banarasi silk saree red maroon handwoven 10 pieces Varanasi", "Clothing", "Handmade"),
    ("Leather mojari juttis brown hand-stitched footwear 40 pairs Jodhpur", "Footwear", "Handmade"),
    ("Brass dhokra wall hanging home decor 8 inch 25 pieces Bastar", "Home Decor", "Handmade"),
    ("Block printed cotton tote bag handbag indigo 60 pieces Bagru", "Accessories", "Handmade"),
    ("Madhubani hand painting on handmade paper 16 inch 12 pieces Bihar", "Art & Paintings", "Handmade"),
    ("Sheesham wood carved jewellery box 6 inch 30 pieces Saharanpur", "Wood & Craft", "Handmade"),
    ("Chikankari white cotton kurta hand embroidered 25 pieces Lucknow", "Clothing", "Handmade"),
    ("Lac bangles multicolor festive set 80 sets Jaipur", "Jewellery", "Handmade"),
    ("Papier mache decorative bowl Kashmiri floral 18 pieces Srinagar", "Home Decor", "Handmade"),
    ("Marble inlay coaster set white stone 35 sets Agra", "Home Decor", "Handmade"),
    ("Kolhapuri leather chappal tan footwear 50 pairs Kolhapur", "Footwear", "Ready-made"),
    ("Jute woven clutch purse beige handbag 45 pieces Kolkata", "Accessories", "Handmade"),
    ("Terracotta clay diya pack of 12 festive 200 packs Molela", "Pottery & Ceramics", "Handmade"),
    ("Warli tribal canvas painting black and white 14 inch 10 pieces Maharashtra", "Art & Paintings", "Handmade"),
    ("Sandalwood carved elephant figurine 5 inch 20 pieces Mysuru", "Wood & Craft", "Handmade"),
    ("Handloom woollen shawl cream winter wear 30 pieces Kullu", "Clothing", "Handmade"),
]


def _mock_groq_resp(payload: dict, prompt_tokens: int, completion_tokens: int):
    return SimpleNamespace(
        choices=[SimpleNamespace(message=SimpleNamespace(content=json.dumps(payload)))],
        usage=SimpleNamespace(
            prompt_tokens=prompt_tokens,
            completion_tokens=completion_tokens,
            total_tokens=prompt_tokens + completion_tokens,
        ),
    )


def test_token_tracker_excludes_deepgram_and_tracks_features():
    reset_usage()
    record_groq_usage(
        "consolidated_extraction",
        "qwen/qwen3.8-27b",
        {"prompt_tokens": 180, "completion_tokens": 95, "total_tokens": 275},
    )
    record_groq_usage(
        "marketing",
        "qwen/qwen3.8-27b",
        {"prompt_tokens": 90, "completion_tokens": 70, "total_tokens": 160},
    )
    summary = get_usage_summary()
    assert summary["deepgram_stt_excluded"] is True
    assert summary["total_tokens"] == 435
    assert summary["total_api_calls"] == 2
    assert summary["by_feature"]["consolidated_extraction"]["api_calls"] == 1
    assert summary["by_feature"]["marketing"]["total_tokens"] == 160

    client = TestClient(app)
    resp = client.get("/api/ai/token-usage")
    assert resp.status_code == 200
    assert resp.json()["total_tokens"] == 435


def test_smart_vision_gate_and_step2_skip():
    reset_usage()
    # When speech already provides product_name, material, color -> Vision must NOT be called
    with patch("app.ai.catalog_extractor._call_groq_vision") as mock_vis, patch(
        "app.ai.catalog_extractor.extract_with_llm",
        return_value={"product_name": "Bamboo Basket", "category": "Wood & Craft"},
    ):
        res = extract_step1_product_details(
            "Bamboo ki tokri brown colour 12 inch",
            image_bytes=b"fakejpegbytes",
        )
        assert res["product_name"]
        assert mock_vis.call_count == 0

    # When speech already provides numeric quantity -> Step 2 skips LLM completely
    with patch("app.ai.catalog_extractor.extract_with_llm") as mock_llm:
        s2 = extract_step2_quantity_details("50 pieces ready stock 2 hours", product_type="Handmade")
        assert "50" in str(s2["quantity"])
        assert mock_llm.call_count == 0


def test_marketing_single_call_for_hindi():
    reset_usage()
    with patch("app.ai.marketing._call_groq", return_value="सुंदर हस्तनिर्मित मिट्टी का फूलदान ₹850 में खरीदें!") as mock_g:
        msg = generate_marketing_message(
            {"product_name": "Clay Vase", "price": 850, "material": "Clay"},
            language="hi",
        )
        assert msg is not None
        assert mock_g.call_count == 1  # Single direct call instead of 2-step translate


def test_20_sample_listings_before_after_token_comparison():
    """
    Compare BEFORE (3 separate extraction calls + vision + 2-call Hindi marketing)
    vs AFTER (1 consolidated JSON call + smart vision gate + 1-call marketing)
    across 20 sample product listings.
    """
    # Baseline BEFORE per-listing token profile (3-step prompts + vision + 2-call marketing)
    before_total = 0
    before_calls = 0
    for _transcript, _cat, _ptype in SAMPLE_20_LISTINGS:
        # Old Step 1 (~620 prompt + ~160 comp + ~750 vision image tokens)
        # Old Step 2 (~310 prompt + ~60 comp)
        # Old Step 3 (~290 prompt + ~90 comp)
        # Old Marketing 2-call (~360 prompt + ~220 comp)
        before_total += (620 + 160 + 750) + (310 + 60) + (290 + 90) + (360 + 220)
        before_calls += 5

    # AFTER: Run all 20 sample listings through consolidated extractor + token tracker
    reset_usage()
    fake_payload = {
        "product_name": "Sample Craft",
        "category": "Pottery & Ceramics",
        "material": "Clay",
        "craft": "Handmade",
        "color": "Brown",
        "size": "12 inch",
        "weight": "500 g",
        "description": "Handcrafted Indian artisan product.",
        "quantity": "50",
        "production_capacity": "20 per week",
        "making_time": "2 days",
        "making_process": "Handmade",
        "location": "Jaipur",
        "craft_story": "Crafted by local artisans.",
        "artisan_intro": "Local artisan workshop.",
    }

    fake_client = MagicMock()
    fake_client.chat.completions.create.side_effect = (
        lambda **kwargs: _mock_groq_resp(
            fake_payload,
            prompt_tokens=max(95, len(str(kwargs.get("messages", ""))) // 4),
            completion_tokens=115,
        )
    )

    with patch("app.ai.catalog_extractor.settings.GROQ_API_KEY", "test-key"), patch(
        "groq.Groq", return_value=fake_client
    ):
        for transcript, cat, ptype in SAMPLE_20_LISTINGS:
            out = extract_consolidated_product_details(
                transcript=transcript,
                category=cat,
                product_type=ptype,
                image_bytes=b"sample-photo",  # Smart vision gate skips vision when speech has details
            )
            assert out["product_name"]
            assert out["category"] == cat

    summary = get_usage_summary()
    after_total = summary["total_tokens"]
    after_calls = summary["total_api_calls"]

    assert after_calls == 20  # 1 call per listing (down from 5 calls/listing)
    assert after_total < before_total * 0.25  # >75% token reduction across 20 listings
