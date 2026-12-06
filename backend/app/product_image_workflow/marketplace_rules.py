"""Versioned marketplace guideline wrapper for Product Image Workflow."""

from __future__ import annotations

from typing import Any, Dict, List

from app.product_studio.marketplace_presets import get_marketplace_preset, get_role_guidelines

RULES_VERSION = "2026.1"


def get_slot_marketplace_restrictions(marketplace: str, role: str, category: str = "") -> List[str]:
    """Return mandatory & recommended marketplace guidelines for a specific slot role."""
    return get_role_guidelines(marketplace, role, category)


def get_marketplace_summary(marketplace: str, category: str = "") -> Dict[str, Any]:
    preset = get_marketplace_preset(marketplace, category)
    preset["rules_version"] = RULES_VERSION
    return preset
