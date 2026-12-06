"""AI Product Image Quality Assistant for HastKala Smart Product Photography Workflow."""

from __future__ import annotations

from typing import Dict, List

from app.product_image_workflow.marketplace_rules import get_marketplace_summary
from app.product_image_workflow.schemas import QualityIssueItem, WorkflowProject, WorkflowSlot


def _img_for_slot(s: WorkflowSlot) -> str | None:
    return s.processed_url or s.thumbnail_url or s.original_url


def review_workflow_quality(proj: WorkflowProject) -> Dict[str, object]:
    """
    Review all captured slots, their quality reports, edit params, verified facts,
    and marketplace rules. Returns actionable issues (never raw exceptions) and a
    concise Hindi/English spoken summary.
    """
    issues: List[QualityIssueItem] = []
    captured_slots = [s for s in proj.slots if s.original_url or s.processed_url]

    if not captured_slots:
        issues.append(
            QualityIssueItem(
                id="iss_no_photos",
                slot_id=proj.slots[0].id if proj.slots else "",
                slot_title="Product Photos",
                category="missing_photos",
                severity="critical",
                problem_en="No product photos have been added yet.",
                problem_hi="अभी तक कोई प्रोडक्ट फोटो नहीं जोड़ी गई है।",
                spoken_en="Please add at least one product photo before continuing.",
                spoken_hi="आगे बढ़ने से पहले कृपया कम से कम एक प्रोडक्ट फोटो जोड़िए।",
                recommendation_en="Capture or import a clear front photo of your product.",
                recommendation_hi="अपने प्रोडक्ट की एक साफ फोटो खींचें या गैलरी से चुनें।",
                fix_action="retake",
                fix_label_en="Add Photo",
                fix_label_hi="फोटो जोड़ें",
            )
        )

    rules_summary = get_marketplace_summary(proj.marketplace, proj.category)
    pure_white_main = bool(rules_summary.get("pure_white_main", True))

    for s in captured_slots:
        url = _img_for_slot(s)
        qr = s.quality_report
        ep = s.edit_params or {}

        # 1. Blurry photo check
        if qr and qr.blur_score < 45:
            issues.append(
                QualityIssueItem(
                    id=f"iss_blur_{s.id}",
                    slot_id=s.id,
                    slot_title=s.title,
                    image_url=url,
                    category="blur",
                    severity="warning",
                    problem_en=f"'{s.title}' looks slightly blurry.",
                    problem_hi=f"'{s.title}' फोटो थोड़ी धुंधली है।",
                    spoken_en=f"Your {s.title} photo looks a bit blurry. Please hold the camera steady and retake it.",
                    spoken_hi="आपकी फोटो थोड़ी धुंधली है। कृपया कैमरा स्थिर रखकर दोबारा फोटो खींचिए।",
                    recommendation_en="Retake in bright light with a steady hand.",
                    recommendation_hi="अच्छी रोशनी में कैमरा स्थिर रखकर दोबारा फोटो लें।",
                    fix_action="retake",
                    fix_label_en="Retake Photo",
                    fix_label_hi="दोबारा फोटो लें",
                )
            )

        # 2. Poor lighting check
        if qr and (qr.brightness < 65 or qr.underexposed_ratio > 0.35):
            issues.append(
                QualityIssueItem(
                    id=f"iss_light_{s.id}",
                    slot_id=s.id,
                    slot_title=s.title,
                    image_url=url,
                    category="lighting",
                    severity="suggestion",
                    problem_en=f"'{s.title}' is a bit dark.",
                    problem_hi=f"'{s.title}' में रोशनी थोड़ी कम है।",
                    spoken_en=f"Your {s.title} photo looks slightly dark. Should I increase the brightness?",
                    spoken_hi=f"'{s.title}' में रोशनी थोड़ी कम है। क्या मैं इसकी चमक बढ़ा दूँ?",
                    recommendation_en="Increase brightness slightly for clearer product details.",
                    recommendation_hi="प्रोडक्ट साफ दिखने के लिए रोशनी थोड़ी बढ़ाएं।",
                    fix_action="increase_brightness",
                    fix_label_en="Brighten Photo",
                    fix_label_hi="रोशनी बढ़ाएं",
                )
            )

        # 3. Cropped edges check
        if qr and qr.edge_cropped:
            issues.append(
                QualityIssueItem(
                    id=f"iss_crop_{s.id}",
                    slot_id=s.id,
                    slot_title=s.title,
                    image_url=url,
                    category="crop",
                    severity="warning",
                    problem_en=f"Part of the product in '{s.title}' is close to the edge.",
                    problem_hi=f"'{s.title}' में प्रोडक्ट का थोड़ा हिस्सा किनारे से कट रहा है।",
                    spoken_en="Part of your product is cropped at the edge. Please keep the full product visible.",
                    spoken_hi="आपके प्रोडक्ट का थोड़ा हिस्सा कट गया है। कृपया पूरा प्रोडक्ट फोटो में दिखाइए।",
                    recommendation_en="Reset crop or retake slightly further back.",
                    recommendation_hi="क्रॉप ठीक करें या थोड़ा दूर से पूरा प्रोडक्ट दिखाएं।",
                    fix_action="fix_crop",
                    fix_label_en="Reset Crop",
                    fix_label_hi="क्रॉप ठीक करें",
                )
            )

        # 4. Main image marketplace background & size check
        if s.role == "main_image":
            bg_mode = ep.get("background_mode")
            if pure_white_main and bg_mode and bg_mode not in ("pure_white",):
                issues.append(
                    QualityIssueItem(
                        id=f"iss_bg_{s.id}",
                        slot_id=s.id,
                        slot_title=s.title,
                        image_url=url,
                        category="marketplace_rule",
                        severity="suggestion",
                        problem_en=f"'{s.title}' does not use a pure white background.",
                        problem_hi=f"'{s.title}' मुख्य फोटो सफेद बैकग्राउंड पर नहीं है।",
                        spoken_en="This main image is not on a pure white background. Amazon recommends pure white for the main photo.",
                        spoken_hi="यह मुख्य फोटो Amazon के नियमों के अनुसार नहीं है। मुख्य फोटो के लिए सफेद बैकग्राउंड इस्तेमाल कीजिए।",
                        recommendation_en="Switch Main Image background to Pure White.",
                        recommendation_hi="मुख्य फोटो के लिए सफेद बैकग्राउंड चुनें।",
                        fix_action="use_white_bg",
                        fix_label_en="Use White BG",
                        fix_label_hi="सफेद बैकग्राउंड लगाएं",
                    )
                )
            cov = float(ep.get("coverage") or (qr.estimated_coverage if qr else 0.85))
            if cov < 0.72:
                issues.append(
                    QualityIssueItem(
                        id=f"iss_cov_{s.id}",
                        slot_id=s.id,
                        slot_title=s.title,
                        image_url=url,
                        category="coverage",
                        severity="suggestion",
                        problem_en=f"Product in '{s.title}' looks a bit small.",
                        problem_hi=f"'{s.title}' में प्रोडक्ट थोड़ा छोटा दिखाई दे रहा है।",
                        spoken_en="Your photo is good, but the product looks a bit small. Making it larger and centered will look better.",
                        spoken_hi="आपकी फोटो अच्छी है, लेकिन प्रोडक्ट थोड़ा छोटा दिखाई दे रहा है। इसे थोड़ा बड़ा करके बीच में रखें।",
                        recommendation_en="Increase product scale to 85% and center it.",
                        recommendation_hi="प्रोडक्ट को थोड़ा बड़ा करके बीच में रखें।",
                        fix_action="enlarge_product",
                        fix_label_en="Enlarge & Center",
                        fix_label_hi="बड़ा और बीच में करें",
                    )
                )

        # 5. Dimensions text & arrow readability check
        if s.role == "dimensions":
            facts = proj.verified_facts or {}
            has_dim = any(facts.get(k) is not None for k in ("length_cm", "width_cm", "height_cm", "weight_grams"))
            if not has_dim:
                issues.append(
                    QualityIssueItem(
                        id=f"iss_dim_missing_{s.id}",
                        slot_id=s.id,
                        slot_title=s.title,
                        image_url=url,
                        category="missing_facts",
                        severity="critical",
                        problem_en=f"No measurements entered for '{s.title}'.",
                        problem_hi=f"'{s.title}' के लिए लंबाई-चौड़ाई नहीं डाली गई है।",
                        spoken_en="Please enter your product dimensions so customers can see the exact size.",
                        spoken_hi="कृपया अपने प्रोडक्ट की लंबाई और चौड़ाई डालिए ताकि ग्राहक सही नाप देख सकें।",
                        recommendation_en="Open Dimensions editor and enter Width, Height, or Length.",
                        recommendation_hi="Dimensions एडिटर खोलकर नाप डालिए।",
                        fix_action="edit_manual",
                        fix_label_en="Enter Dimensions",
                        fix_label_hi="नाप डालें",
                    )
                )
            else:
                ds = ep.get("dimension_style") or {}
                font_sz = float(ds.get("font_size", 26))
                arrow_th = float(ds.get("arrow_thickness", 4))
                if font_sz < 24:
                    issues.append(
                        QualityIssueItem(
                            id=f"iss_dim_font_{s.id}",
                            slot_id=s.id,
                            slot_title=s.title,
                            image_url=url,
                            category="dimensions_text",
                            severity="suggestion",
                            problem_en=f"Measurement text in '{s.title}' is a bit small.",
                            problem_hi=f"'{s.title}' में माप की लिखाई थोड़ी छोटी है।",
                            spoken_en="The measurement text in your dimensions photo is a bit small. Should I make it larger?",
                            spoken_hi="माप की लिखाई थोड़ी छोटी है। इसे बड़ा कर दूँ ताकि ग्राहक आसानी से पढ़ सकें?",
                            recommendation_en="Increase measurement label font size.",
                            recommendation_hi="माप की लिखाई का आकार बड़ा करें।",
                            fix_action="increase_text_size",
                            fix_label_en="Increase Text Size",
                            fix_label_hi="लिखाई बड़ी करें",
                        )
                    )
                if arrow_th < 3.5:
                    issues.append(
                        QualityIssueItem(
                            id=f"iss_dim_arrow_{s.id}",
                            slot_id=s.id,
                            slot_title=s.title,
                            image_url=url,
                            category="dimensions_arrow",
                            severity="suggestion",
                            problem_en=f"Dimension arrows in '{s.title}' are too thin.",
                            problem_hi=f"'{s.title}' में तीर थोड़े पतले हैं।",
                            spoken_en="Your dimensions are right, but the arrows are hard to see. I recommend making the arrows thicker.",
                            spoken_hi="आपके नाप सही हैं, लेकिन तीर साफ दिखाई नहीं दे रहे। मैं तीर को थोड़ा मोटा करने की सलाह देता हूँ।",
                            recommendation_en="Increase arrow thickness for clear visibility.",
                            recommendation_hi="तीर की मोटाई बढ़ाएं।",
                            fix_action="increase_arrow_thickness",
                            fix_label_en="Thicken Arrows",
                            fix_label_hi="तीर मोटे करें",
                        )
                    )

    total = len(captured_slots)
    if not issues:
        summary_hi = f"आपकी सभी {total} फोटो तैयार और बहुत अच्छी हैं। अब आप इन्हें कन्फर्म करके आगे बढ़ सकते हैं।"
        summary_en = f"All {total} of your photos look great and ready. You can confirm and continue."
    else:
        top = issues[0]
        summary_hi = f"आपकी {total} फोटो तैयार हैं। {top.spoken_hi}"
        summary_en = f"Your {total} photos are ready. {top.spoken_en}"

    return {
        "success": True,
        "total_images": total,
        "issue_count": len(issues),
        "has_critical": any(i.severity == "critical" for i in issues),
        "summary_hi": summary_hi,
        "summary_en": summary_en,
        "issues": [i.model_dump(mode="json") for i in issues],
    }
