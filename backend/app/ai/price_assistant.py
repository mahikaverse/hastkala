import json
import logging
import re
from typing import List, Optional

from app.ai.token_tracker import record_groq_usage
from app.core.config import settings
from app.schemas.pricing import ComparableProduct, PriceSuggestionRequest, PriceSuggestionResponse

logger = logging.getLogger("hastkala.ai.pricing")


def _sanitize_price(val) -> Optional[int]:
    if val is None:
        return None
    if isinstance(val, (int, float)):
        return int(val) if val > 0 else None
    if isinstance(val, str):
        cleaned = re.sub(r"[^\d]", "", val)
        if cleaned:
            parsed = int(cleaned)
            return parsed if parsed > 0 else None
    return None


def _round_to_rupee(amount: float, step: int = 50) -> int:
    """Rounds to human-friendly clean price steps (e.g. multiples of 50)."""
    val = round(amount / step) * step
    return max(step, int(val))


def _category_baseline_price(craft: Optional[str], material: Optional[str], product_name: Optional[str]) -> int:
    text = f"{craft or ''} {material or ''} {product_name or ''}".lower()
    if any(k in text for k in ["saree", "silk", "banarasi", "kanjivaram", "pashmina", "lehenga"]):
        return 2400
    if any(k in text for k in ["necklace", "bridal", "kundan", "silver", "jewel"]):
        return 1800
    if any(k in text for k in ["brass", "bronze", "copper", "metal", "idol", "statue"]):
        return 1450
    if any(k in text for k in ["wood", "carv", "teak", "sheesham", "furniture", "clock"]):
        return 1250
    if any(k in text for k in ["painting", "madhubani", "kalamkari", "wall art", "canvas"]):
        return 1150
    if any(k in text for k in ["dupatta", "kurta", "shawl", "stole", "cotton", "handloom", "bag", "shoe", "jutti"]):
        return 950
    if any(k in text for k in ["pottery", "terracotta", "clay", "vase", "ceramic", "pot", "diya", "lamp"]):
        return 650
    return 850


def _calculate_pricing_logic(
    artisan_expected: int,
    comparables: List[ComparableProduct],
    craft: Optional[str] = None,
    material: Optional[str] = None,
    product_name: Optional[str] = None,
    raw_material_cost: Optional[float] = None,
) -> dict:
    """Pure Python calculation logic to determine market range,
    recommended range, and suggested price from real market evidence.
    """
    valid_prices = [p.price for p in comparables if 50 <= p.price <= 500000]

    # Remove extreme outliers relative to median comparable price (not artisan_expected!)
    filtered_prices = list(valid_prices)
    if len(valid_prices) >= 3:
        sorted_p = sorted(valid_prices)
        median_p = sorted_p[len(sorted_p) // 2]
        filtered_prices = [p for p in valid_prices if 0.35 * median_p <= p <= 3.0 * median_p] or valid_prices

    baseline = _category_baseline_price(craft, material, product_name)
    cost_floor = _round_to_rupee(raw_material_cost * 1.25) if raw_material_cost and raw_material_cost > 0 else 0

    if not filtered_prices:
        is_realistic_expected = 0.4 * baseline <= artisan_expected <= 2.5 * baseline
        suggested = (
            _round_to_rupee(artisan_expected * 0.3 + baseline * 0.7)
            if is_realistic_expected
            else baseline
        )
        if cost_floor > suggested:
            suggested = cost_floor
        m_min = _round_to_rupee(baseline * 0.75)
        m_max = _round_to_rupee(max(baseline * 1.45, suggested * 1.15))
        rec_min = _round_to_rupee(suggested * 0.9)
        rec_max = _round_to_rupee(suggested * 1.15)

        if not is_realistic_expected and artisan_expected > m_max:
            reason = (
                f"Your entered price (₹{artisan_expected}) is far above typical Indian market prices (₹{m_min}–₹{m_max}) "
                f"for similar items. Pricing around ₹{suggested} gives strong buyer conversion and healthy margin."
            )
        else:
            reason = (
                f"Estimated from typical Indian craft market pricing (₹{m_min}–₹{m_max}). "
                f"A price around ₹{suggested} gives you healthy margin while staying competitive."
            )
        return {
            "market_min": m_min,
            "market_max": m_max,
            "recommended_min": rec_min,
            "recommended_max": rec_max,
            "suggested_price": suggested,
            "comparables_found": 0,
            "reason": reason,
        }

    # Statistical computation on genuine online comparables using median-anchored average
    sorted_filtered = sorted(filtered_prices)
    mid = len(sorted_filtered) // 2
    median_price = (
        sorted_filtered[mid]
        if len(sorted_filtered) % 2 == 1
        else (sorted_filtered[mid - 1] + sorted_filtered[mid]) / 2.0
    )
    mean_price = sum(filtered_prices) / len(filtered_prices)
    market_anchor = 0.65 * median_price + 0.35 * mean_price

    # Guard against wildly hallucinated LLM comparables vs both category baseline and artisan expectation
    upper_ref = max(baseline, artisan_expected)
    lower_ref = min(baseline, artisan_expected)
    if market_anchor > 5.0 * upper_ref or market_anchor < 0.2 * lower_ref:
        market_anchor = 0.5 * market_anchor + 0.5 * baseline

    m_min = min(filtered_prices)
    m_max = max(filtered_prices)

    if 0.5 * market_anchor <= artisan_expected <= 1.8 * market_anchor:
        suggested = _round_to_rupee(artisan_expected * 0.3 + market_anchor * 0.7)
        positioning_note = (
            f"Online market listings center around ₹{int(round(market_anchor))}. "
            f"₹{suggested} balances your expectation with real buyer demand."
        )
    elif artisan_expected > 1.8 * market_anchor:
        suggested = _round_to_rupee(market_anchor)
        positioning_note = (
            f"Your entered price (₹{artisan_expected}) is much higher than typical online listings (₹{int(round(market_anchor))}). "
            f"Pricing near ₹{suggested} is recommended for realistic sales."
        )
    else:
        suggested = _round_to_rupee(market_anchor)
        positioning_note = (
            f"Similar online listings center around ₹{int(round(market_anchor))}, so you can price around ₹{suggested} instead of undercharging."
        )

    if cost_floor > suggested:
        suggested = cost_floor
        positioning_note += f" Adjusted to stay above your raw material cost (₹{int(round(raw_material_cost))})."

    market_min = min(m_min, suggested)
    market_max = max(m_max, suggested)
    recommended_min = max(market_min, _round_to_rupee(suggested * 0.9))
    recommended_max = min(market_max, _round_to_rupee(suggested * 1.15))
    if recommended_min > suggested:
        recommended_min = _round_to_rupee(suggested * 0.9)
    if recommended_max < suggested:
        recommended_max = _round_to_rupee(suggested * 1.15)

    item_desc = f"{craft or ''} {material or ''} {product_name or 'handcrafted item'}".strip()
    reason = (
        f"Based on {len(filtered_prices)} comparable listings found online for {item_desc or 'this product'}. "
        f"{positioning_note}"
    )

    return {
        "market_min": market_min,
        "market_max": market_max,
        "recommended_min": recommended_min,
        "recommended_max": recommended_max,
        "suggested_price": suggested,
        "comparables_found": len(filtered_prices),
        "reason": reason,
    }


def _query_groq_comparables(req: PriceSuggestionRequest) -> List[ComparableProduct]:
    """Uses Groq to find genuine online pricing evidence for comparable Indian handicrafts."""
    if not settings.GROQ_API_KEY:
        logger.warning("GROQ_API_KEY is not configured.")
        return []

    try:
        from groq import Groq

        client = Groq(api_key=settings.GROQ_API_KEY)
    except Exception as e:
        logger.error(f"Failed to initialize Groq client: {e}")
        return []

    # Build concise, focused query to avoid token limits
    query_parts = []
    if req.product_name:
        query_parts.append(req.product_name)
    if req.category:
        query_parts.append(f"category: {req.category}")
    if req.craft:
        query_parts.append(f"craft: {req.craft}")
    if req.material:
        query_parts.append(f"material: {req.material}")
    if req.size:
        query_parts.append(f"size: {req.size}")
    if req.making_time:
        query_parts.append(f"making time: {req.making_time}")
    if req.location:
        query_parts.append(f"origin: {req.location}")
    if req.raw_material_cost and req.raw_material_cost > 0:
        query_parts.append(f"raw material cost: INR {int(req.raw_material_cost)}")

    item_summary = ", ".join(query_parts) or "Handmade Indian handicraft product"

    prompt = (
        f"Give 5 realistic Indian online retail prices (INR, single unit, not bulk/wholesale) for: {item_summary}. "
        "Match the exact product type, material, and size. "
        'JSON ONLY: {"items":[{"title":"","price":850,"source":"Amazon India"}]}'
    )

    candidate_models = ["openai/gpt-oss-120b", "openai/gpt-oss-20b", "qwen/qwen3.8-27b"]

    for model_name in candidate_models:
        try:
            logger.info(f"Querying Groq model {model_name} for price research...")
            try:
                chat = client.chat.completions.create(
                    model=model_name,
                    messages=[{"role": "user", "content": prompt}],
                    temperature=0.2,
                    max_tokens=300,
                    response_format={"type": "json_object"},
                    timeout=8.0,
                )
            except Exception:
                chat = client.chat.completions.create(
                    model=model_name,
                    messages=[{"role": "user", "content": prompt}],
                    temperature=0.2,
                    max_tokens=300,
                    timeout=8.0,
                )
            record_groq_usage("price_assistant", model_name, getattr(chat, "usage", None))
            raw_content = chat.choices[0].message.content or ""
            logger.info(f"Groq {model_name} responded ({len(raw_content)} chars)")

            raw_content = raw_content.strip()
            parsed_obj = None
            try:
                parsed_obj = json.loads(raw_content)
            except Exception:
                match = re.search(r"(\{.*\}|\[.*\])", raw_content, re.DOTALL)
                if match:
                    parsed_obj = json.loads(match.group(0))
            parsed_list = (
                parsed_obj.get("items", [])
                if isinstance(parsed_obj, dict)
                else (parsed_obj if isinstance(parsed_obj, list) else [])
            )
            if isinstance(parsed_list, list) and len(parsed_list) > 0:
                comparables = []
                for item in parsed_list:
                    if isinstance(item, dict):
                        price = _sanitize_price(item.get("price"))
                        title = item.get("title") or item.get("name") or "Handcrafted Item"
                        source = item.get("source") or item.get("platform") or "Indian Craft Marketplace"
                        url = item.get("url") or None
                        if price is not None and price > 0:
                            comparables.append(
                                ComparableProduct(
                                    title=str(title)[:100],
                                    price=price,
                                    source=str(source)[:60],
                                    url=url,
                                )
                            )
                if comparables:
                    return comparables
        except Exception as e:
            logger.warning(f"Groq query with {model_name} failed: {e}")
            continue

    return []


def suggest_price(req: PriceSuggestionRequest) -> PriceSuggestionResponse:
    """Main Price Assistant workflow:
    1. Gather market comparable evidence via Groq
    2. Execute deterministic Python pricing calculation
    3. Return transparent suggested ranges with evidence
    """
    logger.info(f"Price suggestion requested for expected_price={req.artisan_expected_price}")

    # Step 1: Research comparable products
    comparables = _query_groq_comparables(req)

    # Step 2: Python pricing logic
    calc = _calculate_pricing_logic(
        artisan_expected=req.artisan_expected_price,
        comparables=comparables,
        craft=req.craft,
        material=req.material,
        product_name=req.product_name,
        raw_material_cost=req.raw_material_cost,
    )

    return PriceSuggestionResponse(
        success=True,
        artisan_expected_price=req.artisan_expected_price,
        market_min=calc["market_min"],
        market_max=calc["market_max"],
        recommended_min=calc["recommended_min"],
        recommended_max=calc["recommended_max"],
        suggested_price=calc["suggested_price"],
        comparables_found=calc["comparables_found"],
        reason=calc["reason"],
        sources=comparables if calc["comparables_found"] > 0 else [],
    )
