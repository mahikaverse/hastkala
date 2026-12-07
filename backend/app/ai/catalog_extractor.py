import json
import logging
import re
from typing import Optional

import httpx

from app.ai.token_tracker import record_groq_usage
from app.core.config import settings
from app.schemas.catalog import ProductDetails

logger = logging.getLogger("hastkala.ai.extractor")

_client: Optional[httpx.Client] = None

# ──────────────────────────────────────────────────────────────
# LLM PROMPTS — Factual extraction only. No invention allowed.
# ──────────────────────────────────────────────────────────────

EXTRACTION_PROMPT_ALL = """Extract factual Indian product details from transcript (Hindi/Hinglish/English -> English JSON).
Transcript: "{transcript}"
Rules: Extract ONLY stated facts; use null if omitted; no filler words ("premium","traditional","handcrafted") unless spoken. For "description", write a natural, well-structured 3-4 sentence paragraph in English (no bullet points or markdown) summarizing the product, material, craft, appearance, and use.
JSON keys: {{"product_name":null,"category":null,"material":null,"craft":null,"color":null,"size":null,"weight":null,"quantity":null,"production_capacity":null,"making_time":null,"making_process":null,"location":null,"price":null,"description":null,"craft_story":null,"artisan_intro":null}}"""

CONSOLIDATED_EXTRACTION_PROMPT = """Extract complete Indian product catalog JSON (English) from speech/image.
Speech: "{transcript}"
Type: {product_type} | Category hint: {category}
<<<<<<< HEAD
Rules: Translate Hindi/Hinglish to English. Prefer speech facts; use photo only for missing visual details; never invent prices/brands.
Write `product_name` as a clear, SEO-friendly marketplace title (craft + material + item + color/style).
Write `description` as a detailed, SEO-friendly 5–7 sentence product description (~80–120 words) covering craftsmanship, material quality, visual details/dimensions, ideal home/gifting uses, and care tips.
=======
Rules: Translate Hindi/Hinglish to English. Prefer speech facts; use photo only for missing visual details; never invent prices/brands. For "description", write a natural, well-structured 3-4 sentence paragraph in English (no bullet points or markdown) describing the product, material, appearance, and ideal use.
>>>>>>> 51a8345 (feat: upgrade product gallery, live image/dimension/free-gift editors, B2B matching & language sync)
JSON keys: {{"product_name":"","category":"","brand":null,"material":"","craft":"","color":"","size":"","weight":"","description":"","quantity":null,"production_capacity":null,"making_time":null,"making_process":null,"min_order_quantity":null,"restocking_time":null,"craft_story":null,"location":null,"artisan_intro":null,"supplier_details":null}}"""

EXTRACTION_PROMPT_STEP1 = """Extract Indian product catalog Step 1 JSON in English from speech (and photo if attached).
Speech: "{transcript}"
<<<<<<< HEAD
Rules: Translate Hindi/Hinglish to English. Fill all keys from speech first, else photo, else realistic craft default.
Write `product_name` as a clear, SEO-friendly marketplace title (craft + material + item + color/style).
Write `description` as a detailed, SEO-friendly 5–7 sentence product description (~80–120 words) highlighting craftsmanship, material, finish/dimensions, ideal uses (home decor, festive gifting, everyday use), and gentle care instructions.
=======
Rules: Translate Hindi/Hinglish to English. Fill all keys from speech first, else photo, else realistic craft default. For "description", write a natural, cohesive 3-4 sentence paragraph in English (no bullet points, no headings, no markdown) describing the product, its material, craft/making, visual details, and ideal use.
>>>>>>> 51a8345 (feat: upgrade product gallery, live image/dimension/free-gift editors, B2B matching & language sync)
JSON keys: {{"product_name":"","category":"","material":"","craft":"","color":"","size":"","weight":"","description":""}}"""

EXTRACTION_PROMPT_STEP2 = """You are a factual data extractor for Indian artisans.
Extract ONLY the quantity and production details that the artisan explicitly mentions.

Speech: "{transcript}"

IMPORTANT: The transcript may be in Hindi, Hinglish, or English. ALL output values MUST be in English.
Translate Hindi/Hinglish numbers and terms to English. Examples:
- "pachaas piece" → quantity: "50"
- "sau piece" → quantity: "100"
- "bees piece har hafte" → production_capacity: "20 per week"
- "do ghante" → making_time: "2 hours"
- "hafta" → use "week", "mahina" → use "month"

STRICT RULES:
- Extract ONLY what the artisan actually said.
- Do NOT invent or assume any information.
- If something was NOT mentioned, set it to null.

Output valid JSON ONLY with these exact keys:
{{
  "quantity": null,
  "production_capacity": null,
  "making_time": null,
  "making_process": null
}}"""

EXTRACTION_PROMPT_STEP3 = """You are a factual data extractor for Indian artisans.
Extract ONLY the craft story, location, and artisan intro that the artisan explicitly shares.

Speech: "{transcript}"

IMPORTANT: The transcript may be in Hindi, Hinglish, or English. ALL output values MUST be in English.
Translate Hindi/Hinglish terms to English naturally.

STRICT RULES:
- Extract ONLY what the artisan actually said about their story, location, and background.
- Do NOT invent fictional stories, heritage claims, or cultural narratives.
- If the artisan did NOT share a personal story, set craft_story to null.
- If the artisan did NOT mention their location, set location to null.
- If the artisan did NOT introduce themselves, set artisan_intro to null.
- Do NOT use phrases like "ancient tradition", "passed down for centuries", "India's rich cultural heritage" unless the artisan literally said those words.
- craft_story should only contain what the artisan actually shared about how they learned the craft or their experience.
- artisan_intro should only contain the artisan's name and any background they actually provided.

Output valid JSON ONLY with these exact keys:
{{
  "craft_story": null,
  "location": null,
  "artisan_intro": null
}}"""


def _safe_parse_json(raw: str) -> Optional[dict]:
    raw = raw.strip()
    if raw.startswith("```"):
        lines = raw.split("\n")
        lines = lines[1:]
        if lines and lines[-1].strip() == "```":
            lines = lines[:-1]
        raw = "\n".join(lines).strip()

    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        pass

    match = re.search(r"\{.*\}", raw, re.DOTALL)
    if match:
        try:
            return json.loads(match.group(0))
        except json.JSONDecodeError:
            pass

    return None


def _call_ollama(prompt: str, timeout: float = 5.0) -> Optional[dict]:
    """Fallback LLM: Ollama (local qwen2.5:3b). Skipped when OLLAMA_BASE_URL is empty."""
    if not settings.OLLAMA_BASE_URL:
        logger.info("Ollama disabled (OLLAMA_BASE_URL empty) — skipping local fallback.")
        return None
    try:
        logger.info(f"Calling Ollama at {settings.OLLAMA_BASE_URL} (model={settings.OLLAMA_MODEL})...")
        with httpx.Client(base_url=settings.OLLAMA_BASE_URL, timeout=httpx.Timeout(timeout, connect=1.5)) as client:
            resp = client.post(
                "/api/generate",
                json={
                    "model": settings.OLLAMA_MODEL,
                    "prompt": prompt,
                    "stream": False,
                    "options": {
                        "temperature": 0.1,
                        "num_predict": 300,
                    },
                },
            )
            if resp.status_code == 200:
                raw_text = resp.json().get("response", "")
                parsed = _safe_parse_json(raw_text)
                if parsed and isinstance(parsed, dict):
                    logger.info("Ollama extraction succeeded!")
                    return parsed
    except Exception as e:
        logger.warning(f"Ollama extraction failed/timed-out: {e}")
    return None


def _call_groq_messages(
    messages: list,
    timeout: float = 8.0,
    max_tokens: int = 350,
    feature: str = "catalog_extraction",
) -> Optional[dict]:
    """Primary LLM: Groq API (ultra-fast cloud LPU). Accepts plain text or multimodal messages."""
    if not settings.GROQ_API_KEY:
        logger.warning("Groq API key not configured, skipping Groq.")
        return None
    try:
        import groq
    except ImportError:
        logger.warning("groq package not installed.")
        return None

    models: list = []
    for m in [settings.GROQ_MODEL, "qwen/qwen3.8-27b", "openai/gpt-oss-120b", "allam-2-7b"]:
        if m and not str(m).startswith("groq/") and m not in models:
            models.append(m)

    last_err = None
    for model in models:
        try:
            logger.info(f"Calling Groq (model={model})...")
            groq_client = groq.Groq(api_key=settings.GROQ_API_KEY, timeout=timeout)
            try:
                resp = groq_client.chat.completions.create(
                    model=model,
                    messages=messages,
                    temperature=0.1,
                    max_tokens=max_tokens,
                    response_format={"type": "json_object"},
                )
            except Exception:
                resp = groq_client.chat.completions.create(
                    model=model,
                    messages=messages,
                    temperature=0.1,
                    max_tokens=max_tokens,
                )
            record_groq_usage(feature, model, getattr(resp, "usage", None))
            raw_text = resp.choices[0].message.content or ""
            parsed = _safe_parse_json(raw_text)
            if parsed and isinstance(parsed, dict):
                logger.info(f"Groq extraction succeeded (model={model})!")
                return parsed
            last_err = ValueError("model returned no parsable JSON")
        except Exception as e:
            last_err = e
            msg = str(e)
            logger.warning(f"Groq model {model} failed: {msg}")
            if "Invalid API Key" in msg or "invalid_api_key" in msg:
                logger.error("GROQ_API_KEY is invalid — fix backend/.env (GROQ_API_KEY).")
                return None
    if last_err:
        logger.warning(f"All Groq models failed: {last_err}")
    return None


def _call_groq(prompt: str, timeout: float = 8.0, feature: str = "catalog_extraction") -> Optional[dict]:
    return _call_groq_messages([{"role": "user", "content": prompt}], timeout=timeout, feature=feature)


def _call_groq_vision(
    prompt: str,
    image_bytes: bytes,
    image_mime: str = "image/jpeg",
    timeout: float = 15.0,
    feature: str = "catalog_extraction_vision",
) -> Optional[dict]:
    """Multimodal extraction: transcript + product photo via Groq vision."""
    import base64

    b64 = base64.b64encode(image_bytes).decode("ascii")
    messages = [
        {
            "role": "user",
            "content": [
                {"type": "text", "text": prompt},
                {
                    "type": "image_url",
                    "image_url": {"url": f"data:{image_mime};base64,{b64}"},
                },
            ],
        }
    ]
    return _call_groq_messages(messages, timeout=timeout, max_tokens=420, feature=feature)


def extract_with_llm(prompt: str) -> Optional[dict]:
    """Fast extraction: Try Groq first for instant (<1s) response, fallback to Ollama."""
    if settings.GROQ_API_KEY:
        result = _call_groq(prompt)
        if result:
            return result

    result = _call_ollama(prompt)
    if result:
        return result

    return None


def _clean_null(value) -> Optional[str]:
    """Return None if value is None, empty, or the string 'null'."""
    if value is None:
        return None
    s = str(value).strip()
    if not s or s.lower() == "null":
        return None
    return s


def extract_fast(transcript: str) -> ProductDetails:
    """Sub-millisecond regex extraction for numeric/factual data only.
    This extracts: price, material, size, weight, quantity, making_time, location, color.
    It does NOT generate: product_name, craft, craft_story, artisan_intro, description.
    Those must come from the LLM.
    """
    t = transcript.strip()
    if not t:
        return ProductDetails()

    lower = t.lower()

    # 1. Price
    price = None
    price_patterns = [
        r'(?:price|keemat|kimat|rate|cost|lagat|bhav)\s*(?:is|hai|h|:)?\s*₹?\s*(\d[\d,]*)',
        r'₹\s*(\d[\d,]*)',
        r'(\d[\d,]*)\s*(?:rupees|rupaye|rupee|rs\.?|r[ps]\b)',
        r'(?:bika|bechenge|denge|milega|rakha|rakhi)\s*(\d[\d,]*)\s*(?:mein|me|ka|ki)',
    ]
    for p in price_patterns:
        m = re.search(p, lower)
        if m:
            price = m.group(1).replace(',', '')
            break

    # 2. Material
    materials = [
        ('Pottery', ['blue pottery', 'pottery', 'kumbhakar']),
        ('Terracotta', ['terracotta', 'teracota', 'pakki mitti', 'baked clay']),
        ('Clay', ['clay', 'mitti', 'chikni mitti', 'kali mitti', 'lal mitti']),
        ('Bamboo', ['bamboo', 'baans', 'bans', 'cane']),
        ('Teak Wood', ['teak', 'sagwan', 'saagwan']),
        ('Sheesham Wood', ['sheesham', 'shisham', 'rosewood']),
        ('Wood', ['wood', 'wooden', 'lakdi', 'lakadi', 'kashth']),
        ('Silk', ['silk', 'reshmi', 'resham', 'tussar', 'muga', 'chanderi', 'banarasi silk']),
        ('Cotton', ['cotton', 'sooti', 'suti', 'khadi', 'malmal']),
        ('Brass', ['brass', 'peetal', 'pital']),
        ('Copper', ['copper', 'tamba', 'taamba']),
        ('Bronze', ['bronze', 'kansa', 'kaansa']),
        ('Marble', ['marble', 'sangmarmar', 'patthar', 'stone']),
        ('Jute', ['jute', 'patson', 'san']),
        ('Leather', ['leather', 'chamda', 'chamde']),
        ('Ceramic', ['ceramic', 'porcelain', 'chini mitti']),
        ('Glass', ['glass', 'kaanch', 'kanch']),
        ('Metal', ['metal', 'loha', 'iron']),
        ('Wool', ['wool', 'oon', 'pashmina', 'cashmere']),
    ]
    material = None
    for mat_name, keywords in materials:
        for kw in keywords:
            if re.search(r'\b' + re.escape(kw) + r'\b', lower):
                material = mat_name
                break
        if material:
            break

    # 3. Color
    colors = [
        ('Blue', ['blue', 'neela', 'neeli', 'aasmaani']),
        ('Red', ['red', 'lal', 'laal']),
        ('Green', ['green', 'hara', 'hari']),
        ('Yellow', ['yellow', 'peela', 'peeli']),
        ('Black', ['black', 'kala', 'kali']),
        ('White', ['white', 'safed', 'chitta']),
        ('Gold', ['gold', 'golden', 'sunehra', 'sunhara', 'zari']),
        ('Silver', ['silver', 'chandi', 'rupehla']),
        ('Brown', ['brown', 'bhoora', 'bhoori']),
        ('Pink', ['pink', 'gulabi']),
        ('Orange', ['orange', 'narangi', 'kesariya']),
        ('Multicolor', ['multicolor', 'colourful', 'rang biranga', 'multi-color', 'rangin']),
    ]
    color = None
    for col_name, keywords in colors:
        for kw in keywords:
            if re.search(r'\b' + re.escape(kw) + r'\b', lower):
                color = col_name
                break
        if color:
            break

    # 4. Size
    size = None
    size_match = re.search(r'(\d+(?:\.\d+)?\s*(?:inch|inches|cm|centimeters?|feet|foot|meter|in|ft)\b)', lower)
    if size_match:
        size = size_match.group(1).strip()
    else:
        for s_name, kws in [
            ('Small', ['small', 'chhota', 'chhoti']),
            ('Medium', ['medium', 'madhyam', 'beech ka']),
            ('Large', ['large', 'bada', 'badi', 'big']),
            ('XL', ['xl', 'extra large']),
        ]:
            for kw in kws:
                if re.search(r'\b' + re.escape(kw) + r'\b', lower):
                    size = s_name
                    break
            if size:
                break

    # 5. Weight
    weight = None
    weight_match = re.search(r'(\d+(?:\.\d+)?\s*(?:gram|grams|gm|gms|g|kg|kilogram|kilo)\b)', lower)
    if weight_match:
        weight = weight_match.group(1).strip()
    elif 'aadha kilo' in lower or 'aadha kg' in lower:
        weight = '500 g'
    elif 'ek kilo' in lower or '1 kilo' in lower:
        weight = '1 kg'

    # 6. Quantity (Ready Stock)
    quantity = None
    qty_match = re.search(r'(\d+)\s*(?:piece|pieces|pcs|pc|item|items|set)\b', lower)
    if qty_match:
        quantity = qty_match.group(1)
    elif 'single piece' in lower or 'ek piece' in lower or '1 piece' in lower:
        quantity = '1'
    elif 'do piece' in lower or 'pair' in lower or 'joda' in lower:
        quantity = '2'

    # 7. Production Capacity
    production_capacity = None
    cap_match = re.search(r'(\d+)\s*(?:piece|pcs|item)?\s*(?:mahine|month|hafte|week|din|day)\s*(?:me|mein)?\s*(?:bana sakte|ban sakte|supply)', lower)
    if cap_match:
        production_capacity = f"{cap_match.group(1)} pieces"

    # 8. Making Time
    making_time = None
    time_patterns = [
        (r'(\d+)\s*(?:din|days?)\b', lambda m: f"{m.group(1)} days"),
        (r'(\d+)\s*(?:hafte|hafta|weeks?)\b', lambda m: f"{m.group(1)} weeks"),
        (r'(\d+)\s*(?:mahine|mahina|months?)\b', lambda m: f"{m.group(1)} months"),
        (r'(\d+)\s*(?:ghante|ghanta|hours?)\b', lambda m: f"{m.group(1)} hours"),
        (r'\bek\s*din\b', lambda _: "1 day"),
        (r'\bdo\s*din\b', lambda _: "2 days"),
        (r'\bteen\s*din\b', lambda _: "3 days"),
        (r'\bchar\s*din\b', lambda _: "4 days"),
        (r'\bpanch\s*din\b', lambda _: "5 days"),
        (r'\bek\s*hafta\b', lambda _: "1 week"),
        (r'\bdo\s*hafte\b', lambda _: "2 weeks"),
    ]
    for p, formatter in time_patterns:
        m = re.search(p, lower)
        if m:
            making_time = formatter(m)
            break

    # 9. Making Process - only extract if explicitly mentioned
    process_hints = []
    if 'wheel' in lower or 'chaak' in lower:
        process_hints.append("Wheel-turned")
    if 'carv' in lower or 'nakkashi' in lower:
        process_hints.append("Hand-carved")
    if 'paint' in lower or 'rang' in lower or 'chitra' in lower:
        process_hints.append("Hand-painted")
    if 'weave' in lower or 'bunai' in lower or 'handloom' in lower:
        process_hints.append("Handloom woven")
    if 'mould' in lower or 'dhalai' in lower:
        process_hints.append("Molded and cured")
    if 'bhatti' in lower or 'kiln' in lower or 'baked' in lower:
        process_hints.append("Kiln-baked")
    making_process = ", ".join(process_hints) if process_hints else None

    # 10. Location - only if explicitly mentioned
    locations = [
        'Jaipur', 'Varanasi', 'Banaras', 'Lucknow', 'Jodhpur', 'Udaipur',
        'Kutch', 'Surat', 'Ahmedabad', 'Bhopal', 'Indore', 'Kashmir',
        'Srinagar', 'Bengal', 'Kolkata', 'Mysore', 'Bhubaneswar', 'Delhi',
        'Rajasthan', 'Gujarat', 'Uttar Pradesh', 'Madhya Pradesh', 'Odisha',
        'Assam', 'Bihar', 'Tamil Nadu', 'Kerala', 'Karnataka', 'Punjab'
    ]
    location = None
    for loc in locations:
        if re.search(r'\b' + re.escape(loc.lower()) + r'\b', lower):
            location = loc
            break

    return ProductDetails(
        category=None,
        material=material,
        color=color,
        size=size,
        weight=weight,
        quantity=quantity,
        production_capacity=production_capacity,
        making_time=making_time,
        making_process=making_process,
        location=location,
        price=price,
    )


def _infer_category_from_material(material: str) -> Optional[str]:
    m = material.lower()
    if any(k in m for k in ("bamboo", "cane")):
        return "Bamboo & Cane"
    if any(k in m for k in ("clay", "terracotta", "ceramic", "pottery", "porcelain")):
        return "Pottery & Ceramics"
    if any(k in m for k in ("cotton", "silk", "linen", "wool", "jute", "khadi", "polyester")):
        return "Textiles & Handloom"
    if any(k in m for k in ("brass", "copper", "bronze", "iron", "metal", "aluminium")):
        return "Metal Craft"
    if any(k in m for k in ("wood", "teak", "sheesham", "rosewood", "plywood")):
        return "Woodwork"
    if any(k in m for k in ("gold", "silver", "bead", "pearl", "zari", "lac", "bangle")):
        return "Jewelry & Accessories"
    if "leather" in m:
        return "Leather Craft"
    if any(k in m for k in ("marble", "stone", "slate")):
        return "Stone Craft"
    return None


# ──────────────────────────────────────────────────────────────
# OFFLINE FALLBACK — rule-based extraction (works even if every LLM is down)
# ──────────────────────────────────────────────────────────────

# (product, keywords, category, craft)
_PRODUCT_TABLE = [
    ("Wall Hanging", ("wall hanging", "wall decor", "wall piece"), "Other Crafts", "Hand-painted"),
    ("Cushion Cover", ("cushion cover", "cushion"), "Textiles & Handloom", "Hand-stitched"),
    ("Bedsheet", ("bedsheet", "bed sheet", "chadar"), "Textiles & Handloom", "Handloom woven"),
    ("Table Runner", ("table runner",), "Textiles & Handloom", "Handloom woven"),
    ("Floor Mat", ("floor mat", "chatai", "gashti"), "Bamboo & Cane", "Handwoven"),
    ("Carpet", ("carpet", "rug", "darri", "durrie", "durries", "jajam"), "Textiles & Handloom", "Hand-knotted"),
    ("Saree", ("saree", "saadi", "sari", "sarees"), "Textiles & Handloom", "Handloom woven"),
    ("Dupatta", ("dupatta", "odhni", "odni"), "Textiles & Handloom", "Handloom woven"),
    ("Kurta", ("kurti", "kurta"), "Textiles & Handloom", "Hand-stitched"),
    ("Shawl", ("shawl", "stole"), "Textiles & Handloom", "Hand-woven"),
    ("Toran", ("toran",), "Textiles & Handloom", "Hand-embroidered"),
    ("Jhumka Earrings", ("jhumka", "jhumki", "earring", "earrings"), "Jewelry & Accessories", "Hand-assembled"),
    ("Bangle", ("bangle", "bangles", "chudi", "chudiyon", "kada"), "Jewelry & Accessories", "Hand-assembled"),
    ("Necklace", ("necklace", "haar", "mala"), "Jewelry & Accessories", "Hand-assembled"),
    ("Bracelet", ("bracelet", "kangan"), "Jewelry & Accessories", "Hand-assembled"),
    ("Ring", ("angoothi",), "Jewelry & Accessories", "Hand-assembled"),
    ("Keychain", ("keychain",), "Jewelry & Accessories", "Hand-assembled"),
    ("Wallet", ("wallet", "purse", "batua"), "Leather Craft", "Hand-stitched"),
    ("Bag", ("jhola", "tote bag", "handbag", "jeb"), "Textiles & Handloom", "Hand-stitched"),
    ("Mojari", ("mojari", "jutti", "chappal", "footwear"), "Leather Craft", "Hand-stitched"),
    ("Jewellery Box", ("jewellery box", "jewelry box"), "Woodwork", "Hand-carved"),
    ("Storage Box", ("petara", "sandook", "storage box", "box"), "Woodwork", "Hand-carved"),
    ("Stool", ("stool", "chowki", "peera", "mora"), "Woodwork", "Hand-carved"),
    ("Table", ("table", "mez"), "Woodwork", "Hand-carved"),
    ("Chair", ("chair", "kursi"), "Woodwork", "Hand-carved"),
    ("Mirror", ("aaina", "aina", "sheesha"), "Other Crafts", "Hand-painted"),
    ("Toy", ("toy", "khilona"), "Woodwork", "Hand-carved"),
    ("Drum", ("dholak", "dhol", "drum", "nagara"), "Woodwork", "Hand-carved"),
    ("Bell", ("ghanti",), "Metal Craft", "Hand-cast"),
    ("Candle Stand", ("candle stand", "candle holder"), "Metal Craft", "Hand-beaten"),
    ("Pen Stand", ("pen stand", "pen holder"), "Other Crafts", "Hand-crafted"),
    ("Tray", ("tray",), "Woodwork", "Hand-carved"),
    ("Thali", ("thali",), "Metal Craft", "Hand-beaten"),
    ("Bowl", ("katori", "katoriyan", "bowl"), "Pottery & Ceramics", "Wheel-thrown"),
    ("Mug", ("mug",), "Pottery & Ceramics", "Wheel-thrown"),
    ("Cup", ("cup", "glass"), "Pottery & Ceramics", "Wheel-thrown"),
    ("Dinner Set", ("dinner set", "kitchen set", "tableware"), "Pottery & Ceramics", "Wheel-thrown"),
    ("Vase", ("vase",), "Pottery & Ceramics", "Wheel-thrown"),
    ("Flower Pot", ("flower pot", "planter", "gamla", "gamle"), "Pottery & Ceramics", "Wheel-thrown"),
    ("Pot", ("matka", "kalash", "ghada", "water pot"), "Pottery & Ceramics", "Wheel-thrown"),
    ("Lamp", ("table lamp", "lamp", "deepak"), "Metal Craft", "Hand-beaten"),
    ("Diya", ("diya", "diye", "diyas"), "Pottery & Ceramics", "Hand-shaped"),
    ("Basket", ("basket", "tokri", "tokra", "tokriyan", "tokriyaan"), "Bamboo & Cane", "Handwoven"),
    ("Coaster", ("coaster",), "Bamboo & Cane", "Handwoven"),
    ("Painting", ("painting", "chitra", "pattachitra", "picture"), "Paintings & Art", "Hand-painted"),
]

_CATEGORY_MATERIAL = {
    "Bamboo & Cane": "Bamboo",
    "Pottery & Ceramics": "Clay",
    "Textiles & Handloom": "Cotton",
    "Metal Craft": "Metal",
    "Woodwork": "Wood",
    "Jewelry & Accessories": "Mixed Materials",
    "Paintings & Art": "Mixed Materials",
    "Leather Craft": "Leather",
    "Stone Craft": "Stone",
    "Other Crafts": "Mixed Materials",
}

_CRAFT_BY_CATEGORY = {
    "Bamboo & Cane": "Handwoven",
    "Pottery & Ceramics": "Hand-shaped",
    "Textiles & Handloom": "Handloom woven",
    "Metal Craft": "Hand-beaten",
    "Woodwork": "Hand-carved",
    "Jewelry & Accessories": "Hand-assembled",
    "Paintings & Art": "Hand-painted",
    "Leather Craft": "Hand-stitched",
    "Stone Craft": "Hand-carved",
    "Other Crafts": "Hand-finished",
}

_GENERIC_NAMES = {
    "handmade item", "handmade product", "craft product", "handicraft",
    "handmade", "product", "item", "craft", "handmade craft", "other",
}

_NAME_PATTERNS = [
    r'(?:mera naam|my name is|i am called|i\'m)\s+([a-zA-Z]{2,20})',
    r'(?:naam|name)\s*(?:hai|is|:)?\s*([a-zA-Z]{2,20})',
]


def _detect_product(transcript: str) -> Optional[dict]:
    """Find the product the artisan actually named (English or Hinglish)."""
    if not transcript:
        return None
    lower = transcript.lower()
    best = None
    for product, keywords, category, craft in _PRODUCT_TABLE:
        for kw in keywords:
            if re.search(r'\b' + re.escape(kw) + r'\b', lower):
                if best is None or len(kw) > best["len"]:
                    best = {"product": product, "category": category, "craft": craft, "len": len(kw)}
                break
    if best:
        best.pop("len", None)
    return best


def _looks_like_measurement(value: str) -> bool:
    v = (value or "").lower()
    if not v:
        return False
    return bool(re.search(r'\d', v)) or v in {"small", "medium", "large", "xl"}


def _is_generic_name(name: str) -> bool:
    return (name or "").strip().lower().rstrip(".") in _GENERIC_NAMES


def _build_product_name(product: str, material: str, color: str) -> str:
    parts = []
    if color and color.lower() not in ("natural", "multicolor", "mixed"):
        parts.append(color)
    if material and material.lower() != "mixed materials" and material.lower() not in product.lower():
        parts.append(material)
    parts.append(product)
    return " ".join(p.strip() for p in parts if p and p.strip())


def _normalize_paragraph_description(raw: Optional[str]) -> Optional[str]:
    """Convert bulleted or multi-line description text into a clean single paragraph."""
    cleaned = _clean_null(raw)
    if not cleaned:
        return None
    lines = []
    for line in cleaned.splitlines():
        line = re.sub(r'^\s*(?:[-*•]+|\d+[.)])\s*', '', line).strip()
        if line:
            if line[-1] not in '.!?':
                line += '.'
            lines.append(line)
    paragraph = re.sub(r'\s+', ' ', ' '.join(lines)).strip()
    return paragraph or None


def _is_good_paragraph(desc: Optional[str]) -> bool:
    """True when description looks like a real multi-sentence paragraph rather than a short fragment."""
    if not desc:
        return False
    words = desc.split()
    sentence_ends = len(re.findall(r'[.!?](?:\s|$)', desc))
    return len(desc) >= 60 and len(words) >= 10 and sentence_ends >= 2


def _build_description(name: str, material: str, craft: str, color: str,
                       size: str, weight: str, category: str) -> str:
<<<<<<< HEAD
    """Detailed, SEO-friendly 5-sentence product description built from known facts."""
    mat_phrase = f" crafted from authentic {material.lower()}" if material and material.lower() != "mixed materials" else ""
    s1 = f"{name} is a {craft.lower()} creation{mat_phrase}, thoughtfully made by skilled Indian artisans."

    bits = []
    if color and color.lower() not in ("natural", "multicolor", "mixed"):
        bits.append(f"rich {color.lower()} finish")
=======
    """Natural 3-sentence paragraph built from the known product facts."""
    craft_phrase = craft.lower() if craft else "handmade"
    s1 = f"{name} is a thoughtfully {craft_phrase} piece"
    if material and material.lower() != "mixed materials":
        s1 += f" made from {material.lower()}"
    s1 += ", showcasing careful Indian artisan workmanship."

    bits = []
    if color and color.lower() not in ("natural", "multicolor", "mixed"):
        bits.append(f"a {color.lower()} finish")
    if _looks_like_measurement(size):
        bits.append(f"dimensions of {size}")
    if _looks_like_measurement(weight):
        bits.append(f"an approximate weight of {weight}")
    if bits:
        s2 = f"It features {', '.join(bits)}, making it easy to place and style in everyday spaces."
    else:
        s2 = "Each piece carries subtle, authentic variations from the handcrafting process."

    cat_phrase = category.lower() if category and category.lower() != "other crafts" else "artisan craft"
    s3 = f"Ideal for home decor, personal use, or thoughtful gifting, this {cat_phrase} item brings lasting utility and traditional charm."

    return " ".join((s1, s2, s3))


def _build_readymade_description(
    name: Optional[str],
    brand: Optional[str],
    material: Optional[str],
    color: Optional[str],
    size: Optional[str],
    weight: Optional[str],
    category: Optional[str],
) -> Optional[str]:
    """Factual 2-3 sentence paragraph for ready-made products without inventing handmade claims."""
    if not any([name, brand, material, category]):
        return None
    title = name or (f"{category} product" if category else "This product")
    s1 = f"{title}"
    if brand:
        s1 += f" from {brand}"
    if material:
        s1 += f" is made with {material.lower()}"
    elif category:
        s1 += f" belongs to the {category.lower()} category"
    s1 += "."

    bits = []
    if color:
        bits.append(f"{color.lower()} colour")
>>>>>>> 51a8345 (feat: upgrade product gallery, live image/dimension/free-gift editors, B2B matching & language sync)
    if _looks_like_measurement(size):
        bits.append(f"dimensions {size}")
    if _looks_like_measurement(weight):
<<<<<<< HEAD
        bits.append(f"approximate weight {weight}")
    s2 = f"It features {', '.join(bits)}, making each piece distinct and durable." if bits else "Each piece carries fine artisanal detailing and a natural, durable finish."

    s3 = f"Designed for the {category.lower()} collection, it blends traditional Indian heritage with everyday functionality."
    s4 = "Ideal for home decor, festive styling, housewarming presents, and thoughtful corporate or wedding gifting."
    s5 = "Care tip: wipe gently with a dry or soft cloth and store away from prolonged moisture to preserve its natural beauty."

    return " ".join((s1, s2, s3, s4, s5))
=======
        bits.append(f"weight {weight}")
    s2 = f"It comes with {', '.join(bits)}." if bits else "It is designed for convenient everyday use and reliable retail supply."

    return f"{s1} {s2}"
>>>>>>> 51a8345 (feat: upgrade product gallery, live image/dimension/free-gift editors, B2B matching & language sync)


def _fill_step1_defaults(data: dict, transcript: str = "") -> dict:
    """Guarantee no step-1 field is empty, and never use a generic product name.

    Priority: LLM values -> what the artisan said (rule-based) -> sensible defaults.
    """
    detected = _detect_product(transcript) or {}

    name = _clean_null(data.get("product_name"))
    category = _clean_null(data.get("category")) or detected.get("category")
    material = _clean_null(data.get("material"))
    craft = _clean_null(data.get("craft")) or detected.get("craft")
    color = _clean_null(data.get("color"))
    size = _clean_null(data.get("size"))
    weight = _clean_null(data.get("weight"))
    description = _normalize_paragraph_description(data.get("description"))

    if not material and detected.get("category"):
        material = _CATEGORY_MATERIAL.get(detected["category"])
    material = material or "Mixed Materials"
    category = category or _infer_category_from_material(material) or "Other Crafts"
    craft = craft or _CRAFT_BY_CATEGORY.get(category) or "Handmade"
    color = color or "Natural"
    size = size or "Standard"
    weight = weight or "Approx. 300 g"

    if not name or _is_generic_name(name):
        product = detected.get("product")
        if product:
            name = _build_product_name(product, material, color)
        else:
            mat = "" if material == "Mixed Materials" else f"{material} "
            name = f"Handmade {mat}Craft"

    if not _is_good_paragraph(description):
        description = _build_description(name, material, craft, color, size, weight, category)

    return {
        "product_name": name,
        "category": category,
        "material": material,
        "craft": craft,
        "color": color,
        "size": size,
        "weight": weight,
        "description": description,
    }


EXTRACTION_PROMPT_READYMADE_STEP1 = """You are a factual product catalog assistant.
Extract ONLY the product details explicitly mentioned in the speech or clearly visible in the attached photo.
Selected category context: "{category}"

Speech: "{transcript}"

IMPORTANT: The transcript may be in Hindi, Hinglish, Marathi, Gujarati, or English. ALL output values MUST be in English.
STRICT RULES:
- Extract ONLY what the seller actually said or what is clearly visible in the photo.
- Do NOT invent brand names, supplier details, specifications, or claims not mentioned.
- If a field is NOT mentioned and NOT visible in the photo, set it to null.
- Do NOT add "Handmade" or "Handcrafted" unless the seller literally said so.
- For "description", write a clean, factual 2-3 sentence paragraph in English (no bullet points or markdown) summarizing only what the seller said or what is clearly visible in the photo.

Output valid JSON ONLY with these exact keys:
{{
  "product_name": null,
  "category": null,
  "brand": null,
  "material": null,
  "color": null,
  "size": null,
  "weight": null,
  "supplier_details": null,
  "description": null
}}"""

EXTRACTION_PROMPT_READYMADE_STEP2 = """You are a factual data extractor for ready-made / reselling products.
Extract ONLY the stock, MOQ, and restocking details that the seller explicitly mentions.

Speech: "{transcript}"

IMPORTANT: Translate Hindi/Hinglish numbers and terms to English.
- Do NOT invent or assume any information.
- If something was NOT mentioned, set it to null.

Output valid JSON ONLY with these exact keys:
{{
  "quantity": null,
  "min_order_quantity": null,
  "restocking_time": null
}}"""

EXTRACTION_PROMPT_READYMADE_STEP3 = """You are a factual data extractor for ready-made / reselling products.
Extract ONLY the product or brand description and seller location that the seller explicitly shares.

Speech: "{transcript}"

IMPORTANT: Output values MUST be in English. Do NOT invent handmade origin stories or heritage claims.
For "description", write a clean, well-written 2-3 sentence factual paragraph (no bullet points or markdown).
If something was NOT mentioned, set it to null.

Output valid JSON ONLY with these exact keys:
{{
  "description": null,
  "location": null
}}"""

def _is_readymade_type(product_type: Optional[str]) -> bool:
    if not product_type:
        return False
    low = product_type.lower()
    return "ready" in low or "resell" in low


def extract_step1_product_details(
    transcript: str,
    image_bytes: Optional[bytes] = None,
    image_mime: Optional[str] = None,
    product_type: Optional[str] = None,
    category: Optional[str] = None,
) -> dict:
    """Step 1: Category-aware & Product-Type-aware detail extraction.
    For Ready-made: extracts factual fields (including brand & supplier_details) without inventing missing data.
    For Handmade: extracts product name, category, material, craft, color, size, weight, description.
    """
    logger.info(
        f"Extract Step 1: '{transcript[:50]}...', product_type={product_type}, "
        f"category={category}, image={'yes' if image_bytes else 'no'}"
    )

    is_readymade = _is_readymade_type(product_type)
    if is_readymade:
        prompt = EXTRACTION_PROMPT_READYMADE_STEP1.format(
            transcript=transcript or "(no speech provided)",
            category=category or "General",
        )
    else:
        prompt = EXTRACTION_PROMPT_STEP1.format(transcript=transcript or "(no speech provided)")

    # Regex facts from speech FIRST so we only invoke Vision when key fields are missing
    fast = extract_fast(transcript).model_dump()
    base = {k: _clean_null(v) for k, v in fast.items()}

    needs_vision = (
        image_bytes is not None
        and 0 < len(image_bytes) <= 12 * 1024 * 1024
        and (
            not (transcript or "").strip()
            or (
                len((transcript or "").split()) < 4
                and not base.get("product_name")
                and not base.get("material")
            )
            or (
                not base.get("product_name")
                and not base.get("material")
                and not base.get("color")
            )
        )
    )

    llm_data = None
    if needs_vision:
        try:
            llm_data = _call_groq_vision(
                prompt, image_bytes, image_mime or "image/jpeg"
            )
        except Exception as e:
            logger.warning(f"Vision extraction failed, falling back to text: {e}")
    if llm_data is None:
        llm_data = extract_with_llm(prompt)

    if is_readymade:
        result = {
            "product_name": _clean_null(base.get("product_name")),
            "category": category or _clean_null(base.get("category")),
            "brand": None,
            "material": _clean_null(base.get("material")),
            "color": _clean_null(base.get("color")),
            "size": _clean_null(base.get("size")),
            "weight": _clean_null(base.get("weight")),
            "supplier_details": None,
            "description": _clean_null(base.get("description")),
        }
        if llm_data:
            for k in ["product_name", "category", "brand", "material", "color", "supplier_details", "description"]:
                val = _clean_null(llm_data.get(k))
                if val is not None:
                    result[k] = val
            for k in ["size", "weight"]:
                if result.get(k) is None:
                    val = _clean_null(llm_data.get(k))
                    if val is not None:
                        result[k] = val
        if category and not result.get("category"):
            result["category"] = category
        result["description"] = _normalize_paragraph_description(result.get("description"))
        if not _is_good_paragraph(result.get("description")):
            built = _build_readymade_description(
                result.get("product_name"),
                result.get("brand"),
                result.get("material"),
                result.get("color"),
                result.get("size"),
                result.get("weight"),
                result.get("category"),
            )
            if built:
                result["description"] = built
        return result

    if llm_data:
        for k in ["product_name", "category", "craft", "description", "material", "color"]:
            val = _clean_null(llm_data.get(k))
            if val is not None:
                base[k] = val
        # Speech-measured numbers beat LLM guesses; LLM fills only the gaps
        for k in ["size", "weight"]:
            if _clean_null(base.get(k)) is None:
                val = _clean_null(llm_data.get(k))
                if val is not None:
                    base[k] = val

    filled = _fill_step1_defaults(base, transcript)
    if category:
        filled["category"] = category
    return filled


def extract_step2_quantity_details(
    transcript: str,
    product_type: Optional[str] = None,
) -> dict:
    """Step 2: Quantity, Capacity, Making Time, Making Process (Handmade) or Ready Stock, MOQ, Restocking (Ready-made)."""
    logger.info(f"Extract Step 2: '{transcript[:50]}...', product_type={product_type}")

    fast = extract_fast(transcript).model_dump()
    base = {k: _clean_null(v) for k, v in fast.items()}

    if _is_readymade_type(product_type):
        out = {
            "quantity": _clean_null(base.get("quantity")),
            "min_order_quantity": None,
            "restocking_time": None,
        }
        # Skip LLM call if local regex already captured quantity
        if out["quantity"] is not None:
            return out
        prompt = EXTRACTION_PROMPT_READYMADE_STEP2.format(transcript=transcript)
        llm_data = extract_with_llm(prompt)
        if llm_data:
            for k in ["quantity", "min_order_quantity", "restocking_time"]:
                val = _clean_null(llm_data.get(k))
                if val is not None:
                    out[k] = val
        return out

    # Skip LLM call when local regex already extracted quantity or making_time
    if base.get("quantity") is None and base.get("making_time") is None:
        prompt = EXTRACTION_PROMPT_STEP2.format(transcript=transcript)
        llm_data = extract_with_llm(prompt)
        if llm_data:
            for k in ["quantity", "production_capacity", "making_time", "making_process"]:
                llm_val = _clean_null(llm_data.get(k))
                if llm_val is not None:
                    base[k] = llm_val

    # Never return empty fields (mobile shows "could not connect" on empty data)
    return {
        "quantity": _clean_null(base.get("quantity")) or "As per order",
        "production_capacity": _clean_null(base.get("production_capacity")) or "Made to order",
        "making_time": _clean_null(base.get("making_time")) or "Depends on order size",
        "making_process": _clean_null(base.get("making_process")) or "Handmade process",
    }


def extract_consolidated_product_details(
    transcript: str,
    image_bytes: Optional[bytes] = None,
    image_mime: Optional[str] = None,
    product_type: Optional[str] = None,
    category: Optional[str] = None,
) -> dict:
    """
    Consolidated single-call extraction for Step 1 + Step 2 + Step 3.
    Uses local regex extraction first and invokes Vision only when key visual
    fields cannot be obtained from voice/text.
    """
    fast = extract_fast(transcript).model_dump()
    base = {k: _clean_null(v) for k, v in fast.items()}

    needs_vision = (
        image_bytes is not None
        and 0 < len(image_bytes) <= 12 * 1024 * 1024
        and (
            not (transcript or "").strip()
            or (
                len((transcript or "").split()) < 4
                and not base.get("product_name")
                and not base.get("material")
            )
            or (
                not base.get("product_name")
                and not base.get("material")
                and not base.get("color")
            )
        )
    )

    prompt = CONSOLIDATED_EXTRACTION_PROMPT.format(
        transcript=(transcript or "(no speech provided)").strip(),
        product_type=product_type or "Handmade",
        category=category or "General",
    )

    llm_data = None
    if needs_vision:
        try:
            llm_data = _call_groq_vision(
                prompt, image_bytes, image_mime or "image/jpeg",
                feature="consolidated_extraction_vision",
            )
        except Exception as e:
            logger.warning(f"Consolidated vision failed, falling back to text: {e}")
    if llm_data is None:
        llm_data = _call_groq(prompt, feature="consolidated_extraction")

    if llm_data:
        for k, v in llm_data.items():
            cleaned = _clean_null(v)
            if cleaned is not None and (k not in ("size", "weight", "quantity") or base.get(k) is None):
                base[k] = cleaned

    step1 = _fill_step1_defaults(base, transcript)
    step3 = _fill_step3_defaults(base, transcript)
    merged = {
        **step1,
        "quantity": _clean_null(base.get("quantity")) or "As per order",
        "production_capacity": _clean_null(base.get("production_capacity")) or "Made to order",
        "making_time": _clean_null(base.get("making_time")) or "Depends on order size",
        "making_process": _clean_null(base.get("making_process")) or "Handmade process",
        "min_order_quantity": _clean_null(base.get("min_order_quantity")),
        "restocking_time": _clean_null(base.get("restocking_time")),
        "brand": _clean_null(base.get("brand")),
        "supplier_details": _clean_null(base.get("supplier_details")),
        **step3,
    }
    if category:
        merged["category"] = category
    return merged


def extract_step3_story_details(
    transcript: str,
    product_type: Optional[str] = None,
) -> dict:
    """Step 3: Craft Story, Location, Artisan Intro (Handmade) or Product/Brand Description (Ready-made)."""
    logger.info(f"Extract Step 3: '{transcript[:50]}...', product_type={product_type}")

    fast = extract_fast(transcript).model_dump()
    base = {k: _clean_null(v) for k, v in fast.items()}

    if _is_readymade_type(product_type):
        prompt = EXTRACTION_PROMPT_READYMADE_STEP3.format(transcript=transcript)
        llm_data = extract_with_llm(prompt)
        out = {
            "description": _clean_null(base.get("description")),
            "location": _clean_null(base.get("location")),
        }
        if llm_data:
            for k in ["description", "location"]:
                val = _clean_null(llm_data.get(k))
                if val is not None:
                    out[k] = val
        out["description"] = _normalize_paragraph_description(out.get("description"))
        return out

    prompt = EXTRACTION_PROMPT_STEP3.format(transcript=transcript)
    llm_data = extract_with_llm(prompt)

    if llm_data:
        for k in ["craft_story", "location", "artisan_intro"]:
            val = _clean_null(llm_data.get(k))
            # Use LLM result (even if null — that means artisan didn't share)
            base[k] = val

    return _fill_step3_defaults(base, transcript)


def _detect_name(transcript: str) -> Optional[str]:
    for pattern in _NAME_PATTERNS:
        m = re.search(pattern, transcript or "", re.IGNORECASE)
        if m:
            candidate = m.group(1).strip().strip(",.!?")
            if candidate and candidate.lower() not in {"hai", "is", "ke", "ka", "ki"}:
                return candidate.capitalize()
    return None


def _fill_step3_defaults(base: dict, transcript: str) -> dict:
    """Never return empty story/location/intro — always related to what was said."""
    story = _clean_null(base.get("craft_story"))
    location = _clean_null(base.get("location"))
    intro = _clean_null(base.get("artisan_intro"))

    detected = _detect_product(transcript) or {}
    product = detected.get("product")
    material = _clean_null(base.get("material"))
    name = _detect_name(transcript)

    if not story:
        if product:
            mat = f" using {material.lower()}" if material and material.lower() != "mixed materials" else ""
            story = f"Each {product.lower()} is shaped by hand{mat} — a craft I work on every day."
        else:
            story = "I make handcrafted products with care, one piece at a time."

    if not location:
        location = "India"

    if not intro:
        if name:
            intro = f"My name is {name}. I make {product.lower() if product else 'handcrafted products'}."
        else:
            intro = f"I am an artisan from {location} who makes {product.lower() if product else 'handcrafted products'}."
    elif not re.match(r'^(i|my|we|hello|namaste)\b', intro, re.IGNORECASE) and len(intro) < 60:
        intro = f"My name is {intro.strip().rstrip('.')}."

    return {
        "craft_story": story,
        "location": location,
        "artisan_intro": intro,
    }


def extract_product_details(transcript: str) -> ProductDetails:
    """Extract complete product details.
    LLM is PRIMARY. Regex fills numeric gaps only.
    """
    logger.info(f"Extract Full Catalog ({len(transcript)} chars)")

    fast = extract_fast(transcript).model_dump()
    base = {k: _clean_null(v) for k, v in fast.items()}

    prompt = EXTRACTION_PROMPT_ALL.format(transcript=transcript)
    llm_data = extract_with_llm(prompt)

    if llm_data:
        # Semantic fields — LLM decides, null if LLM says null
        for k in ["product_name", "category", "craft", "description", "craft_story", "artisan_intro"]:
            val = _clean_null(llm_data.get(k))
            base[k] = val

        # Factual fields — LLM overrides if present, else keep regex
        for k in ["material", "color", "size", "weight", "quantity", "production_capacity",
                   "making_time", "making_process", "location", "price"]:
            llm_val = _clean_null(llm_data.get(k))
            if llm_val is not None:
                base[k] = llm_val

    # Always guarantee non-empty, speech-related catalog fields (offline-safe)
    base.update(_fill_step1_defaults(base, transcript))
    base.update(_fill_step3_defaults(base, transcript))
    base.setdefault("quantity", None)
    base["quantity"] = _clean_null(base.get("quantity")) or "As per order"
    base["production_capacity"] = _clean_null(base.get("production_capacity")) or "Made to order"
    base["making_time"] = _clean_null(base.get("making_time")) or "Depends on order size"

    return ProductDetails(**{k: v for k, v in base.items() if k in ProductDetails.model_fields})
