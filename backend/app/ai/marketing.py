import logging
import re
from typing import Optional

import httpx

from app.ai.token_tracker import record_groq_usage
from app.core.config import settings

logger = logging.getLogger("hastkala.ai.marketing")

MARKETING_PROMPT_DIRECT = """Write a short, attractive WhatsApp marketing message (3-4 sentences max, natural emojis, include ₹{price}, end with CTA) in {target_lang} ONLY.
Use ONLY the product details below. Do NOT invent features, materials, stories, or claims not listed here.
Product: {product_name}
Description: {description}
Material: {material} | Craft: {craft_type} | Category: {category}
Artisan/Store: {artisan_name} ({location}) | Tags: {tags}
Return ONLY the final message text."""


def _has_devanagari(text: str) -> bool:
    for ch in text:
        if '\u0900' <= ch <= '\u097F':
            return True
    return False


def _build_prompt(data: dict, language: str = "en") -> str:
    lang_map = {
        "hi": "natural conversational Hindi (Devanagari script only)",
        "gu": "natural Gujarati",
        "mr": "natural Marathi",
    }
    fields = {
        "target_lang": lang_map.get(language, "English"),
        "product_name": data.get("product_name") or "Craft Item",
        "description": (data.get("description") or "").strip() or "Handcrafted item",
        "material": data.get("material") or "Handmade",
        "craft_type": data.get("craft_type") or "Artisan Craft",
        "category": data.get("category") or "Handicraft",
        "price": data.get("price") or "0",
        "tags": ", ".join((data.get("tags") or [])[:5]) or "handmade",
        "artisan_name": data.get("artisan_name") or "Artisan",
        "location": data.get("location") or "India",
    }
    return MARKETING_PROMPT_DIRECT.format(**fields)


def _call_llm(system_msg: str, user_msg: str, temperature: float = 0.7, max_tokens: int = 400) -> Optional[str]:
    """Call Groq (primary) then Ollama (fallback)."""
    # Try Groq first
    result = _call_groq(system_msg, user_msg, temperature, max_tokens)
    if result:
        return result
    # Fallback to Ollama
    result = _call_ollama(system_msg, user_msg, temperature, max_tokens)
    if result:
        return result
    return None


def _call_ollama(system_msg: str, user_msg: str, temperature: float = 0.7, max_tokens: int = 400) -> Optional[str]:
    if not settings.OLLAMA_BASE_URL:
        logger.info("Marketing: Ollama disabled (OLLAMA_BASE_URL empty) — skipping.")
        return None
    prompt = f"{system_msg}\n\n{user_msg}" if system_msg else user_msg
    try:
        logger.info(f"Marketing: Calling Ollama...")
        with httpx.Client(base_url=settings.OLLAMA_BASE_URL, timeout=httpx.Timeout(30.0, connect=3.0)) as client:
            resp = client.post(
                "/api/generate",
                json={
                    "model": settings.OLLAMA_MODEL,
                    "prompt": prompt,
                    "stream": False,
                    "options": {"temperature": temperature, "num_predict": max_tokens},
                },
            )
            if resp.status_code == 200:
                text = resp.json().get("response", "").strip()
                if text:
                    logger.info("Marketing: Ollama succeeded!")
                    return text
    except Exception as e:
        logger.warning(f"Marketing: Ollama failed: {e}")
    return None


def _call_groq(system_msg: str, user_msg: str, temperature: float = 0.7, max_tokens: int = 400) -> Optional[str]:
    if not settings.GROQ_API_KEY:
        return None
    try:
        import groq

        model_to_use = settings.GROQ_MODEL
        if not model_to_use or model_to_use.startswith("groq/"):
            model_to_use = "qwen/qwen3.8-27b"
        logger.info(f"Marketing: Calling Groq (model={model_to_use})...")
        groq_client = groq.Groq(api_key=settings.GROQ_API_KEY, timeout=15.0)
        messages = []
        if system_msg:
            messages.append({"role": "system", "content": system_msg})
        messages.append({"role": "user", "content": user_msg})
        resp = groq_client.chat.completions.create(
            model=model_to_use,
            messages=messages,
            temperature=temperature,
            max_tokens=max_tokens,
        )
        record_groq_usage("marketing", model_to_use, getattr(resp, "usage", None))
        text = (resp.choices[0].message.content or "").strip()
        if text:
            logger.info("Marketing: Groq succeeded!")
            return text
    except Exception as e:
        logger.warning(f"Marketing: Groq failed: {e}")
    return None


def _clean_llm_output(text: str) -> str:
    cleaned = re.sub(r"<think>.*?</think>", "", text, flags=re.DOTALL).strip()
    return cleaned


def generate_marketing_message(data: dict, language: str = "en") -> Optional[str]:
    """Single-call direct generation in the requested language (cuts token usage ~50%)."""
    prompt = _build_prompt(data, language=language)
    raw = _call_llm("", prompt, temperature=0.7, max_tokens=260)
    return _clean_llm_output(raw) if raw else None


def _is_english_only(text: str) -> bool:
    """Check if text has no Devanagari at all (pure English)."""
    return not _has_devanagari(text)
