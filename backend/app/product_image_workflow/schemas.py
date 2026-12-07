"""Schemas for HastKala Smart Product Image Capture & Workflow Engine."""

from __future__ import annotations

from enum import Enum
from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class SlotStatus(str, Enum):
    PENDING_CAPTURE = "pending_capture"
    CAPTURED = "captured"
    QUALITY_CHECK_FAILED = "quality_check_failed"
    QUALITY_APPROVED = "quality_approved"
    PROCESSING = "processing"
    EDITING = "editing"
    VALIDATION_FAILED = "validation_failed"
    APPROVED = "approved"


class CaptureGuidance(BaseModel):
    angle: str
    positioning: str
    distance: str
    lighting: str
    background: str
    must_be_visible: str
    avoid: str
    reference_example: str


class QualityReport(BaseModel):
    passed: bool
    blur_score: float
    sharpness_score: float
    brightness: float
    underexposed_ratio: float
    overexposed_ratio: float
    width: int
    height: int
    estimated_coverage: float
    edge_cropped: bool
    issues: List[str] = Field(default_factory=list)
    recommendations: List[str] = Field(default_factory=list)


class WorkflowEditEntry(BaseModel):
    id: str
    slot_id: str
    image_url: str
    operation: str
    prompt: str = ""
    created_at: str


class WorkflowSlot(BaseModel):
    id: str
    project_id: str
    sequence: int
    role: str
    title: str
    suggested_title: Optional[str] = None
    capture_instructions: CaptureGuidance
    reference_example: str = ""
    marketplace_restrictions: List[str] = Field(default_factory=list)
    quality_requirements: Dict[str, Any] = Field(default_factory=dict)
    required: bool = True
    original_url: Optional[str] = None
    processed_url: Optional[str] = None
    cutout_url: Optional[str] = None
    thumbnail_url: Optional[str] = None
    status: SlotStatus = SlotStatus.PENDING_CAPTURE
    quality_report: Optional[QualityReport] = None
    validation_report: Optional[Dict[str, Any]] = None
    edit_params: Dict[str, Any] = Field(default_factory=dict)
    custom_instructions: str = ""
    history: List[WorkflowEditEntry] = Field(default_factory=list)
    history_index: int = 0
    created_at: str
    updated_at: str


class WorkflowTemplate(BaseModel):
    id: str
    user_id: str = "system"
    name: str
    category: str
    marketplace: str
    is_system: bool = False
    slots: List[Dict[str, Any]] = Field(default_factory=list)
    created_at: str


class WorkflowProject(BaseModel):
    id: str
    user_id: str = "anonymous"
    product_name: str = ""
    category: str
    subcategory: str = ""
    marketplace: str = "amazon_india"
    preferred_count: int = 5
    template_id: Optional[str] = None
    status: str = "building"  # building, capturing, reviewing, completed, draft
    verified_facts: Dict[str, Any] = Field(default_factory=dict)
    ai_analysis: Optional[Dict[str, Any]] = None
    slots: List[WorkflowSlot] = Field(default_factory=list)
    created_at: str
    updated_at: str


class CreateWorkflowRequest(BaseModel):
    category: str
    subcategory: str = ""
    marketplace: str = "amazon_india"
    product_name: str = ""
    preferred_count: int = 5
    template_id: Optional[str] = None


class SaveTemplateRequest(BaseModel):
    name: str
    category: str
    marketplace: str
    project_id: Optional[str] = None
    slots: Optional[List[Dict[str, Any]]] = None


class AddSlotRequest(BaseModel):
    project_id: str
    role: str = "alternate_angle"
    title: Optional[str] = None
    required: bool = False
    capture_instructions: Optional[CaptureGuidance] = None


class ReorderSlotsRequest(BaseModel):
    project_id: str
    ordered_slot_ids: List[str]


class ProcessImageRequest(BaseModel):
    project_id: str
    slot_id: str
    action: str = "process"  # process, undo, redo, crop, rotate, background, enhance, lifestyle
    background_mode: Optional[str] = None
    custom_instructions: Optional[str] = None
    crop_box: Optional[Dict[str, float]] = None
    rotation_deg: Optional[int] = None
    brightness: Optional[float] = None
    sharpness: Optional[float] = None
    contrast: Optional[float] = None
    coverage: Optional[float] = None
    offset_x: Optional[float] = None
    offset_y: Optional[float] = None
    dimension_style: Optional[Dict[str, Any]] = None
    included_items: Optional[List[Dict[str, Any]]] = None
    included_layout: Optional[str] = None
    selected_accessory_index: Optional[int] = None
    included_bg_color: Optional[str] = None
    verified_facts: Optional[Dict[str, Any]] = None


class SlotActionRequest(BaseModel):
    project_id: str
    slot_id: str


class CompleteWorkflowRequest(BaseModel):
    project_id: str
    save_as_draft: bool = False
    force_continue: bool = False


class UpdateSlotMetaRequest(BaseModel):
    project_id: str
    slot_id: str
    title: Optional[str] = None
    role: Optional[str] = None
    restore_suggested: bool = False


class QualityIssueItem(BaseModel):
    id: str
    slot_id: str
    slot_title: str
    image_url: Optional[str] = None
    category: str
    severity: str  # "critical", "warning", "suggestion"
    problem_en: str
    problem_hi: str
    spoken_en: str
    spoken_hi: str
    recommendation_en: str
    recommendation_hi: str
    fix_action: Optional[str] = None
    fix_label_en: Optional[str] = None
    fix_label_hi: Optional[str] = None
