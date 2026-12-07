import json
import logging
import re
from typing import Any, Dict, List, Optional

import httpx
from fastapi import APIRouter
from pydantic import BaseModel, Field

from app.ai.token_tracker import record_groq_usage
from app.core.config import settings

logger = logging.getLogger("hastkala.api.guide")
router = APIRouter(prefix="/api/ai", tags=["AI Guidance"])

LANGUAGE_NAMES = {
    "en": "English",
    "hi": "natural conversational Hindi (Devanagari script)",
    "mr": "natural conversational Marathi (Devanagari script)",
    "gu": "natural conversational Gujarati (Gujarati script)",
    "te": "natural conversational Telugu (Telugu script)",
    "ta": "natural conversational Tamil (Tamil script)",
    "pa": "natural conversational Punjabi (Gurmukhi script)",
}

FALLBACK_MESSAGES = {
    "en": "Here you can use the highlighted options on this screen. Tap the guide button anytime to hear the steps again.",
    "hi": "इस स्क्रीन पर आप दिख रहे विकल्पों का उपयोग कर सकते हैं। चरण दोबारा सुनने के लिए गाइड बटन दबाएँ।",
    "mr": "या स्क्रीनवर दिसणाऱ्या पर्यायांचा तुम्ही वापर करू शकता. पायऱ्या पुन्हा ऐकण्यासाठी गाइड बटण दाबा.",
    "gu": "આ સ્ક્રીન પર દેખાતા વિકલ્પોનો તમે ઉપયોગ કરી શકો છો. પગલાં ફરી સાંભળવા માટે ગાઇડ બટન દબાવો.",
    "te": "ఈ స్క్రీన్‌పై ఉన్న ఎంపికలను మీరు ఉపయోగించవచ్చు. దశలను మళ్లీ వినడానికి గైడ్ బటన్ నొక్కండి.",
    "ta": "இந்தத் திரையில் உள்ள விருப்பங்களை நீங்கள் பயன்படுத்தலாம். படிகளை மீண்டும் கேட்க வழிகாட்டி பொத்தானை அழுத்தவும்.",
    "pa": "ਇਸ ਸਕ੍ਰੀਨ 'ਤੇ ਦਿੱਤੇ ਵਿਕਲਪਾਂ ਦੀ ਵਰਤੋਂ ਕਰੋ। ਕਦਮ ਦੁਬਾਰਾ ਸੁਣਨ ਲਈ ਗਾਈਡ ਬਟਨ ਦਬਾਓ।",
}


class GuideRequest(BaseModel):
    question: str
    language: str = "en"
    role: str = "seller"
    screen_context: Dict[str, Any] = Field(default_factory=dict)


class GuideResponse(BaseModel):
    success: bool
    answer: str
    highlight_action_id: Optional[str] = None
    suggested_route: Optional[str] = None
    requires_confirmation: bool = False


def _extract_json(text: str) -> Optional[Dict[str, Any]]:
    text = re.sub(r"<think>.*?</think>", "", text, flags=re.DOTALL).strip()
    try:
        return json.loads(text)
    except Exception:
        pass
    match = re.search(r"\{.*\}", text, flags=re.DOTALL)
    if match:
        try:
            return json.loads(match.group(0))
        except Exception:
            pass
    return None


@router.post("/guide", response_model=GuideResponse)
async def contextual_guide(req: GuideRequest):
    """Answer a user's voice/text question using ONLY the current screen context."""
    lang_code = req.language if req.language in LANGUAGE_NAMES else "en"
    target_lang = LANGUAGE_NAMES[lang_code]

    ctx = req.screen_context or {}
    actions: List[Dict[str, Any]] = ctx.get("available_actions") or []
    allowed_ids = {str(a.get("id")) for a in actions if a.get("id")}
    allowed_routes = {str(a.get("route")) for a in actions if a.get("route")}

    system_prompt = (
        "You are HastKala's friendly, patient AI voice assistant helping Indian artisans and buyers navigate the app.\n"
        f"Respond ONLY in {target_lang}. Use simple, warm, spoken-friendly sentences (max 2-3 short sentences).\n"
        "STRICT RULES:\n"
        "1. Answer ONLY using the provided screen_context. NEVER invent features, buttons, prices, or order statuses.\n"
        "2. If the screen is a placeholder or limited feature, honestly state only what works.\n"
        "3. Never reveal passwords or sensitive data.\n"
        "4. Return valid JSON ONLY with keys: "
        '{"answer": "...", "highlight_action_id": null or one of allowed_action_ids, '
        '"suggested_route": null or one of allowed_routes, "requires_confirmation": true/false}.'
    )

    user_prompt = json.dumps(
        {
            "user_role": req.role,
            "user_question": req.question,
            "screen_context": ctx,
            "allowed_action_ids": sorted(allowed_ids),
            "allowed_routes": sorted(allowed_routes),
        },
        ensure_ascii=False,
    )

    raw_text: Optional[str] = None

    if settings.GROQ_API_KEY:
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                res = await client.post(
                    "https://api.groq.com/openai/v1/chat/completions",
                    headers={
                        "Authorization": f"Bearer {settings.GROQ_API_KEY}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "model": settings.GROQ_MODEL,
                        "messages": [
                            {"role": "system", "content": system_prompt},
                            {"role": "user", "content": user_prompt},
                        ],
                        "temperature": 0.3,
                        "max_tokens": 300,
                    },
                )
                if res.status_code == 200:
                    body = res.json()
                    usage = body.get("usage")
                    if usage:
                        record_groq_usage("guide", settings.GROQ_MODEL, usage)
                    raw_text = (
                        body.get("choices", [{}])[0]
                        .get("message", {})
                        .get("content", "")
                    )
        except Exception as e:
            logger.warning(f"Groq guide call failed: {e}")

    if not raw_text and settings.OLLAMA_BASE_URL:
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                res = await client.post(
                    f"{settings.OLLAMA_BASE_URL.rstrip('/')}/api/chat",
                    json={
                        "model": settings.OLLAMA_MODEL,
                        "messages": [
                            {"role": "system", "content": system_prompt},
                            {"role": "user", "content": user_prompt},
                        ],
                        "stream": False,
                    },
                )
                if res.status_code == 200:
                    raw_text = res.json().get("message", {}).get("content", "")
        except Exception as e:
            logger.warning(f"Ollama guide call failed: {e}")

    if raw_text:
        parsed = _extract_json(raw_text)
        if parsed and isinstance(parsed.get("answer"), str) and parsed["answer"].strip():
            hl = parsed.get("highlight_action_id")
            route = parsed.get("suggested_route")
            return GuideResponse(
                success=True,
                answer=parsed["answer"].strip(),
                highlight_action_id=hl if hl in allowed_ids else None,
                suggested_route=route if route in allowed_routes else None,
                requires_confirmation=bool(parsed.get("requires_confirmation", False)),
            )

    return GuideResponse(
        success=False,
        answer=FALLBACK_MESSAGES.get(lang_code, FALLBACK_MESSAGES["en"]),
    )
