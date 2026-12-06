"""Marketplace compliance validation engine for HastKala Product Studio."""

from __future__ import annotations

import cv2
import numpy as np
from PIL import Image

from app.product_studio.marketplace_presets import get_marketplace_preset
from app.product_studio.schemas import CheckOutcome, ComplianceCheckItem, ImageRole, ValidationResult


def validate_studio_image(
    img: Image.Image,
    marketplace: str,
    role: ImageRole,
    category: str = "",
) -> ValidationResult:
    """
    Validate generated/edited image against configurable marketplace & role rules.
    Distinguishes hard failures from recommendations and marks subjective checks
    as 'manual_review_required' instead of falsely claiming automated approval.
    """
    preset = get_marketplace_preset(marketplace, category)
    is_main = role == ImageRole.MAIN_IMAGE
    rules = preset["main_image"] if is_main else preset["secondary_image"]

    checks: list[ComplianceCheckItem] = []
    w, h = img.size
    longest = max(w, h)
    min_res = int(preset.get("min_resolution", 1000))

    # 1. Resolution
    if longest >= min_res:
        checks.append(ComplianceCheckItem(
            name="Resolution",
            outcome=CheckOutcome.PASSED,
            message=f"{w}x{h}px meets minimum {min_res}px requirement.",
        ))
    else:
        checks.append(ComplianceCheckItem(
            name="Resolution",
            outcome=CheckOutcome.FAILED,
            is_hard_failure=True,
            message=f"{w}x{h}px is below {min_res}px minimum.",
        ))

    # 2. Aspect ratio
    ratio = w / max(1, h)
    min_r = float(preset.get("min_aspect_ratio", 0.75))
    max_r = float(preset.get("max_aspect_ratio", 1.33))
    if min_r <= ratio <= max_r:
        checks.append(ComplianceCheckItem(
            name="Aspect Ratio",
            outcome=CheckOutcome.PASSED,
            message=f"Aspect ratio {ratio:.2f} is within {min_r:.2f}–{max_r:.2f}.",
        ))
    else:
        checks.append(ComplianceCheckItem(
            name="Aspect Ratio",
            outcome=CheckOutcome.RECOMMENDATION,
            is_hard_failure=False,
            message=f"Aspect ratio {ratio:.2f} differs from preferred {preset.get('preferred_aspect_ratio', '1:1')}.",
        ))

    arr = np.array(img.convert("RGB"), dtype=np.uint8)

    # 3. Background & product coverage (for main white-bg images)
    if is_main and rules.get("pure_white_required", False):
        border = np.concatenate([
            arr[0, :, :],
            arr[-1, :, :],
            arr[:, 0, :],
            arr[:, -1, :],
        ], axis=0)
        border_min = float(border.mean(axis=1).min())
        min_white = float(rules.get("min_white_rgb", 248))
        if float(border.mean()) >= min_white and border_min >= (min_white - 18):
            checks.append(ComplianceCheckItem(
                name="Background",
                outcome=CheckOutcome.PASSED,
                message="Pure white studio background verified on outer edges.",
            ))
        else:
            checks.append(ComplianceCheckItem(
                name="Background",
                outcome=CheckOutcome.FAILED,
                is_hard_failure=True,
                message=f"Outer background is not pure white (avg {border.mean():.0f}, min {border_min:.0f}).",
            ))

        # Product coverage from non-white mask
        non_white = np.any(arr < 245, axis=2)
        ys, xs = np.where(non_white)
        if len(ys) == 0:
            checks.append(ComplianceCheckItem(
                name="Product Visibility",
                outcome=CheckOutcome.FAILED,
                is_hard_failure=True,
                message="No product pixels detected on canvas.",
            ))
            checks.append(ComplianceCheckItem(
                name="Product Coverage",
                outcome=CheckOutcome.FAILED,
                is_hard_failure=True,
                message="Cannot compute coverage on empty frame.",
            ))
        else:
            checks.append(ComplianceCheckItem(
                name="Product Visibility",
                outcome=CheckOutcome.PASSED,
                message="Product is clearly visible inside frame.",
            ))
            bbox_w = int(xs.max() - xs.min() + 1)
            bbox_h = int(ys.max() - ys.min() + 1)
            coverage = max(bbox_w / max(1, w), bbox_h / max(1, h))
            min_cov = float(rules.get("min_coverage", 0.85))
            if coverage >= min_cov - 0.01:
                checks.append(ComplianceCheckItem(
                    name="Product Coverage",
                    outcome=CheckOutcome.PASSED,
                    message=f"Product covers {coverage * 100:.0f}% of longest frame dimension (min {min_cov * 100:.0f}%).",
                ))
            else:
                checks.append(ComplianceCheckItem(
                    name="Product Coverage",
                    outcome=CheckOutcome.FAILED,
                    is_hard_failure=True,
                    message=f"Product coverage is {coverage * 100:.0f}%, below {min_cov * 100:.0f}% requirement.",
                ))

            # Centering check
            cx = (xs.min() + xs.max()) / (2.0 * w)
            cy = (ys.min() + ys.max()) / (2.0 * h)
            if abs(cx - 0.5) <= 0.08 and abs(cy - 0.5) <= 0.08:
                checks.append(ComplianceCheckItem(
                    name="Product Positioning",
                    outcome=CheckOutcome.PASSED,
                    message="Product is centered.",
                ))
            else:
                checks.append(ComplianceCheckItem(
                    name="Product Positioning",
                    outcome=CheckOutcome.RECOMMENDATION,
                    is_hard_failure=False,
                    message="Product appears slightly off-center.",
                ))

    # 4. Sharpness / quality
    gray = cv2.cvtColor(arr, cv2.COLOR_RGB2GRAY)
    lap_var = float(cv2.Laplacian(gray, cv2.CV_64F).var())
    if lap_var >= 25.0:
        checks.append(ComplianceCheckItem(
            name="Image Quality",
            outcome=CheckOutcome.PASSED,
            message=f"Sharpness score {lap_var:.0f} is clear.",
        ))
    else:
        checks.append(ComplianceCheckItem(
            name="Image Quality",
            outcome=CheckOutcome.RECOMMENDATION,
            is_hard_failure=False,
            message="Image appears slightly soft; consider sharpening or retaking.",
        ))

    # 5. Text / watermark / policy checks cannot be 100% automated -> Manual review required
    checks.append(ComplianceCheckItem(
        name="Text & Watermark Restrictions",
        outcome=CheckOutcome.MANUAL_REVIEW_REQUIRED,
        is_hard_failure=False,
        message="Manual review required to confirm zero promotional text, logos, or watermarks.",
    ))

    has_hard = any(c.is_hard_failure for c in checks)
    has_rec = any(c.outcome == CheckOutcome.RECOMMENDATION for c in checks)
    status = "hard_failure" if has_hard else ("needs_attention" if has_rec else "ready_for_review")

    return ValidationResult(
        marketplace=marketplace,
        role=role.value,
        status=status,
        has_hard_failures=has_hard,
        checks=checks,
    )
