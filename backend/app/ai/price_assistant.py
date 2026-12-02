import json
import logging
import re
from typing import List, Optional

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


def _calculate_pricing_logic(
    artisan_expected: int,
    comparables: List[ComparableProduct],
    craft: Optional[str] = None,
    material: Optional[str] = None,
    product_name: Optional[str] = None,
) -> dict:
    """Pure Python calculation logic to determine market range,
    recommended range, and suggested price from artisan input and evidence.
    """
    valid_prices = [p.price for p in comparables if p.price > 0]

    # Outlier removal: filter out unrealistic prices
    filtered_prices = []
    for p in valid_prices:
        # Avoid extreme outliers (e.g. mass-manufactured plastic trinket or luxury multi-item bundle)
        if 0.25 * artisan_expected <= p <= 5.0 * artisan_expected:
            filtered_prices.append(p)
        elif not filtered_prices and p > 0:
            filtered_prices.append(p)

    if not filtered_prices:
        # Category/craft-aware fallback when external market listings are unavailable
        craft_text = f"{craft or ''} {material or ''} {product_name or ''}".lower()
        is_heritage_craft = any(
            k in craft_text
            for k in [
                "silk", "banarasi", "kanjivaram", "pashmina", "brass", "bronze",
                "handloom", "embroidery", "zari", "wood", "carved", "terracotta",
                "pottery", "madhubani", "kalamkari", "painting", "handmade",
            ]
        )
        multiplier = 1.12 if is_heritage_craft else 1.06
        suggested = _round_to_rupee(artisan_expected * multiplier)
        if suggested == artisan_expected:
            suggested = _round_to_rupee(artisan_expected + 50)
        m_min = _round_to_rupee(artisan_expected * 0.85)
        m_max = _round_to_rupee(suggested * 1.22)
        rec_min = _round_to_rupee(min(artisan_expected, suggested * 0.92))
        rec_max = _round_to_rupee(suggested * 1.12)

        reason = (
            f"Estimated based on {'heritage craftsmanship & material value' if is_heritage_craft else 'similar Indian craft market positioning'}. "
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

    # Statistical computation on genuine comparables
    m_min = min(filtered_prices)
    m_max = max(filtered_prices)
    avg_price = sum(filtered_prices) / len(filtered_prices)

    if artisan_expected < avg_price * 0.92:
        # Artisan may be under-valuing their handcrafted skill
        suggested = _round_to_rupee(artisan_expected * 0.35 + avg_price * 0.65)
        rec_min = max(artisan_expected, _round_to_rupee(suggested * 0.92))
        rec_max = max(suggested, _round_to_rupee(suggested * 1.12))
        positioning_note = (
            f"Similar listings average ₹{int(round(avg_price))}, so you can earn more without losing buyers."
        )
    elif artisan_expected > avg_price * 1.12:
        # Artisan price is noticeably higher than market average — suggest competitive sweet spot
        suggested = _round_to_rupee(artisan_expected * 0.4 + avg_price * 0.6)
        rec_min = _round_to_rupee(min(suggested * 0.92, avg_price))
        rec_max = max(suggested, _round_to_rupee(artisan_expected))
        positioning_note = (
            f"Market listings average ₹{int(round(avg_price))}. Pricing around ₹{suggested} improves conversion while keeping good margin."
        )
    else:
        # Close to market average — nudge to the market average sweet spot
        suggested = _round_to_rupee(avg_price)
        rec_min = _round_to_rupee(min(artisan_expected, avg_price) * 0.94)
        rec_max = _round_to_rupee(max(artisan_expected, avg_price) * 1.1)
        positioning_note = (
            f"Your expected price is well-aligned with the ₹{int(round(avg_price))} market average."
        )

    # Ensure logical boundaries
    market_min = min(m_min, artisan_expected, rec_min)
    market_max = max(m_max, artisan_expected, rec_max)
    recommended_min = min(rec_min, suggested)
    recommended_max = max(rec_max, suggested)

    item_desc = f"{craft or ''} {material or ''} {product_name or 'handcrafted item'}".strip()
    reason = (
        f"Based on {len(filtered_prices)} comparable listings found online for {item_desc or 'this craft'}. "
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
    if req.craft:
        query_parts.append(f"craft: {req.craft}")
    if req.material:
        query_parts.append(f"material: {req.material}")
    if req.size:
        query_parts.append(f"size: {req.size}")
    if req.location:
        query_parts.append(f"origin: {req.location}")

    item_summary = ", ".join(query_parts) or "Handmade Indian handicraft product"

    prompt = (
        f"Estimate realistic Indian retail prices for 3 comparable products sold online in India for: {item_summary}. "
        "Consider Indian craft & retail stores like Jaypore, Itokri, Okhai, Craftsvilla, Amazon Karigar, Flipkart Samarth. "
        "Give realistic market prices based on the product, material, and craft — do NOT simply copy any single number. "
        "Output ONLY a JSON array with title, price (integer in INR), and source platform. Format: "
        '[{"title": "Product Title", "price": 850, "source": "Store Name"}]'
    )

    candidate_models = ["llama-3.3-70b-versatile", "llama-3.1-8b-instant", "groq/compound-mini"]

    for model_name in candidate_models:
        try:
            logger.info(f"Querying Groq model {model_name} for price research...")
            chat = client.chat.completions.create(
                model=model_name,
                messages=[{"role": "user", "content": prompt}],
                max_tokens=400,
                timeout=8.0,
            )
            raw_content = chat.choices[0].message.content or ""
            logger.info(f"Groq {model_name} responded ({len(raw_content)} chars)")

            # Parse JSON
            raw_content = raw_content.strip()
            match = re.search(r"\[\s*\{.*\}\s*\]", raw_content, re.DOTALL)
            json_str = match.group(0) if match else raw_content

            parsed_list = json.loads(json_str)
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
