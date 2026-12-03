"""
Per-feature Groq LLM token usage tracker.
Keeps Deepgram STT strictly separate from Groq LLM token accounting.
Measures actual prompt_tokens, completion_tokens, total_tokens from API responses.
"""
from __future__ import annotations

import threading
from typing import Any, Dict

# Approximate Groq pricing (USD per 1M tokens) for cost estimation
_MODEL_RATES_USD_PER_M: Dict[str, tuple[float, float]] = {
    "qwen/qwen3.8-27b": (0.20, 0.40),
    "qwen/qwen3-32b": (0.29, 0.59),
    "llama-3.1-8b-instant": (0.05, 0.08),
    "llama-3.3-70b-versatile": (0.59, 0.79),
    "openai/gpt-oss-20b": (0.10, 0.30),
    "openai/gpt-oss-120b": (0.15, 0.60),
}
_DEFAULT_RATE = (0.20, 0.40)
_USD_TO_INR = 85.0

_lock = threading.Lock()
_usage_by_feature: Dict[str, Dict[str, Any]] = {}


def _estimate_cost_usd(model: str, prompt_tokens: int, completion_tokens: int) -> float:
    in_rate, out_rate = _MODEL_RATES_USD_PER_M.get(model, _DEFAULT_RATE)
    return (prompt_tokens * in_rate + completion_tokens * out_rate) / 1_000_000.0


def record_groq_usage(feature: str, model: str, usage_obj: Any) -> Dict[str, Any]:
    """Record actual token usage from a Groq chat.completions response or dict."""
    if usage_obj is None:
        return {}

    if isinstance(usage_obj, dict):
        p_tok = int(usage_obj.get("prompt_tokens") or 0)
        c_tok = int(usage_obj.get("completion_tokens") or 0)
        t_tok = int(usage_obj.get("total_tokens") or (p_tok + c_tok))
    else:
        p_tok = int(getattr(usage_obj, "prompt_tokens", 0) or 0)
        c_tok = int(getattr(usage_obj, "completion_tokens", 0) or 0)
        t_tok = int(getattr(usage_obj, "total_tokens", 0) or (p_tok + c_tok))

    cost_usd = _estimate_cost_usd(model, p_tok, c_tok)
    with _lock:
        entry = _usage_by_feature.setdefault(
            feature,
            {
                "feature": feature,
                "model": model,
                "prompt_tokens": 0,
                "completion_tokens": 0,
                "total_tokens": 0,
                "api_calls": 0,
                "estimated_cost_usd": 0.0,
                "estimated_cost_inr": 0.0,
            },
        )
        entry["model"] = model
        entry["prompt_tokens"] += p_tok
        entry["completion_tokens"] += c_tok
        entry["total_tokens"] += t_tok
        entry["api_calls"] += 1
        entry["estimated_cost_usd"] = round(entry["estimated_cost_usd"] + cost_usd, 6)
        entry["estimated_cost_inr"] = round(entry["estimated_cost_usd"] * _USD_TO_INR, 4)

    return {
        "feature": feature,
        "model": model,
        "prompt_tokens": p_tok,
        "completion_tokens": c_tok,
        "total_tokens": t_tok,
        "estimated_cost_usd": round(cost_usd, 6),
        "estimated_cost_inr": round(cost_usd * _USD_TO_INR, 4),
    }


def get_usage_summary() -> Dict[str, Any]:
    """Return aggregated per-feature and overall Groq LLM token usage."""
    with _lock:
        features = {k: dict(v) for k, v in _usage_by_feature.items()}

    total_prompt = sum(v["prompt_tokens"] for v in features.values())
    total_completion = sum(v["completion_tokens"] for v in features.values())
    total_tokens = sum(v["total_tokens"] for v in features.values())
    total_calls = sum(v["api_calls"] for v in features.values())
    total_usd = round(sum(v["estimated_cost_usd"] for v in features.values()), 6)
    return {
        "provider": "groq",
        "deepgram_stt_excluded": True,
        "total_prompt_tokens": total_prompt,
        "total_completion_tokens": total_completion,
        "total_tokens": total_tokens,
        "total_api_calls": total_calls,
        "total_estimated_cost_usd": total_usd,
        "total_estimated_cost_inr": round(total_usd * _USD_TO_INR, 4),
        "by_feature": features,
    }


def reset_usage() -> None:
    with _lock:
        _usage_by_feature.clear()
