"""Pydantic schemas for HastKala AI Product Photography Studio."""

from __future__ import annotations

from enum import Enum
from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class MarketplaceId(str, Enum):
    AMAZON_INDIA = "amazon_india"
    FLIPKART = "flipkart"
    SHOPIFY = "shopify"
    GENERIC_ECOMMERCE = "generic_ecommerce"


class ImageRole(str, Enum):
    MAIN_IMAGE = "main_image"
    INTERIOR_VIEW = "interior_view"
    DIMENSIONS = "dimensions"
    LIFESTYLE = "lifestyle"
    PRODUCT_DETAILS = "product_details"
    PACKAGE_CONTENTS = "package_contents"
    USAGE_INSTRUCTIONS = "usage_instructions"
    PRODUCT_BENEFITS = "product_benefits"
    ALTERNATE_ANGLE = "alternate_angle"


class ImageStatus(str, Enum):
    UPLOADED = "uploaded"
    ANALYSING = "analysing"
    READY_TO_EDIT = "ready_to_edit"
    GENERATING = "generating"
    PROCESSING = "processing"
    VALIDATING = "validating"
    READY = "ready"
    FAILED = "failed"


class CheckOutcome(str, Enum):
    PASSED = "passed"
    FAILED = "failed"
    RECOMMENDATION = "recommendation"
    MANUAL_REVIEW_REQUIRED = "manual_review_required"


class ComplianceCheckItem(BaseModel):
    name: str
    outcome: CheckOutcome
    is_hard_failure: bool = False
    message: str


class ValidationResult(BaseModel):
    marketplace: str
    role: str
    status: str  # "ready_for_review", "hard_failure", "needs_attention"
    has_hard_failures: bool = False
    checks: List[ComplianceCheckItem] = Field(default_factory=list)


class ImageHistoryEntry(BaseModel):
    id: str
    image_id: str
    image_url: str
    thumbnail_url: Optional[str] = None
    prompt: str = ""
    operation: str = "upload"
    created_at: str


class StudioImageCard(BaseModel):
    id: str
    project_id: str
    position: int
    role: ImageRole = ImageRole.MAIN_IMAGE
    custom_label: Optional[str] = None
    suggested_role: Optional[ImageRole] = None
    role_mismatch_note: Optional[str] = None
    original_url: str
    thumbnail_url: Optional[str] = None
    generated_url: Optional[str] = None
    status: ImageStatus = ImageStatus.UPLOADED
    error_message: Optional[str] = None
    custom_instructions: str = ""
    edit_params: Dict[str, Any] = Field(default_factory=dict)
    validation_result: Optional[ValidationResult] = None
    history: List[ImageHistoryEntry] = Field(default_factory=list)
    history_index: int = 0
    created_at: str
    updated_at: str


class ProductAnalysisResult(BaseModel):
    category: str = "handicrafts"
    product_name_suggestion: str = "Handcrafted Product"
    main_colour: str = ""
    material: str = ""
    shape_and_design: str = ""
    visible_craftsmanship: List[str] = Field(default_factory=list)
    product_features: List[str] = Field(default_factory=list)
    visible_accessories: List[str] = Field(default_factory=list)
    packaging_information: str = ""
    available_angles: List[str] = Field(default_factory=list)
    missing_photographs: List[str] = Field(default_factory=list)
    missing_user_inputs: List[str] = Field(default_factory=list)
    image_classifications: List[Dict[str, Any]] = Field(default_factory=list)


class VerifiedProductFacts(BaseModel):
    product_name: Optional[str] = None
    category: Optional[str] = None
    length_cm: Optional[float] = None
    width_cm: Optional[float] = None
    height_cm: Optional[float] = None
    weight_grams: Optional[float] = None
    dimension_unit: str = "cm"
    material_details: Optional[str] = None
    package_contents: List[str] = Field(default_factory=list)
    accessories_included: List[str] = Field(default_factory=list)
    usage_instructions: List[str] = Field(default_factory=list)
    product_benefits: List[str] = Field(default_factory=list)


class StudioProject(BaseModel):
    id: str
    user_id: str = "anonymous"
    product_id: Optional[str] = None
    marketplace: MarketplaceId = MarketplaceId.AMAZON_INDIA
    category: str = "handicrafts"
    status: str = "draft"
    analysis: Optional[ProductAnalysisResult] = None
    verified_facts: VerifiedProductFacts = Field(default_factory=VerifiedProductFacts)
    images: List[StudioImageCard] = Field(default_factory=list)
    created_at: str
    updated_at: str


class AnalyzeRequest(BaseModel):
    project_id: str


class RoleAssignmentItem(BaseModel):
    image_id: str
    role: ImageRole
    custom_label: Optional[str] = None


class AssignRolesRequest(BaseModel):
    project_id: str
    marketplace: Optional[MarketplaceId] = None
    category: Optional[str] = None
    assignments: List[RoleAssignmentItem] = Field(default_factory=list)
    verified_facts: Optional[VerifiedProductFacts] = None


class GenerateRequest(BaseModel):
    project_id: str
    image_ids: Optional[List[str]] = None  # None = generate all pending/selected


class ImageEditRequest(BaseModel):
    action: str = "update"  # "update", "crop", "background", "enhance", "undo", "redo", "duplicate", "custom"
    custom_instructions: Optional[str] = None
    background_mode: Optional[str] = None  # "pure_white", "studio_warm", "lifestyle_ai", "original"
    crop_box: Optional[Dict[str, float]] = None  # {x, y, w, h} normalized 0..1
    brightness: Optional[float] = None
    sharpness: Optional[float] = None
    contrast: Optional[float] = None
    shadow_intensity: Optional[float] = None
    coverage: Optional[float] = None
    verified_facts: Optional[VerifiedProductFacts] = None


class ImageRegenerateRequest(BaseModel):
    custom_instructions: Optional[str] = None
    background_prompt: Optional[str] = None
    seed: Optional[int] = None
    verified_facts: Optional[VerifiedProductFacts] = None


class ReorderImagesRequest(BaseModel):
    project_id: str
    ordered_image_ids: List[str]


class AddImageSlotRequest(BaseModel):
    project_id: str
    role: ImageRole = ImageRole.ALTERNATE_ANGLE
    custom_label: Optional[str] = None
    source_image_id: Optional[str] = None  # duplicate existing or create from existing upload
    custom_instructions: str = ""
