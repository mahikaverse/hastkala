from typing import List, Literal, Optional

from pydantic import BaseModel, Field, field_validator

MATERIAL_CATEGORIES = (
    "Cotton Fabric",
    "Silk Fabric",
    "Denim",
    "Wool",
    "Synthetic Fabric",
    "Yarn / Thread",
    "Mixed Textile",
    "Other",
)

MATERIAL_UNITS = ("kg", "grams", "metres", "pieces")

MATERIAL_CONDITIONS = ("Clean", "Slightly Dirty", "Mixed", "Damaged")

MATERIAL_COLOUR_TYPES = (
    "Single Colour",
    "Multiple Colours / Mixed",
    "Pure White",
    "Natural / Unbleached",
    "Printed / Patterned",
    "Other",
    "Not Sure",
)

MATERIAL_COLOURS = (
    "White",
    "Black",
    "Red",
    "Blue",
    "Green",
    "Yellow",
    "Pink",
    "Orange",
    "Purple",
    "Brown",
    "Grey",
    "Beige",
    "Other",
)

MaterialColourType = Literal[
    "Single Colour",
    "Multiple Colours / Mixed",
    "Pure White",
    "Natural / Unbleached",
    "Printed / Patterned",
    "Other",
    "Not Sure",
]

MaterialCategoryType = Literal[
    "Cotton Fabric",
    "Silk Fabric",
    "Denim",
    "Wool",
    "Synthetic Fabric",
    "Yarn / Thread",
    "Mixed Textile",
    "Other",
]

MaterialUnitType = Literal["kg", "grams", "metres", "pieces"]

MaterialConditionType = Literal["Clean", "Slightly Dirty", "Mixed", "Damaged"]

MaterialManageStatusType = Literal[
    "available",
    "partially_available",
    "fully_used",
    "unavailable",
]


class CircularMaterialCreateRequest(BaseModel):
    material_category: MaterialCategoryType
    quantity: float = Field(..., gt=0, description="Approximate quantity, must be greater than 0")
    unit: MaterialUnitType
    condition: MaterialConditionType
    location: str = Field(..., min_length=1, max_length=255)
    description: Optional[str] = Field(default=None, max_length=1000)
    image_url: Optional[str] = Field(default=None, max_length=2048)
    image_base64: Optional[str] = None
    images_base64: Optional[List[str]] = Field(default=None, max_length=5)
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)
    pincode: Optional[str] = Field(default=None, max_length=20)
    locality: Optional[str] = Field(default=None, max_length=120)
    sub_locality: Optional[str] = Field(default=None, max_length=120)
    city: Optional[str] = Field(default=None, max_length=120)
    state: Optional[str] = Field(default=None, max_length=120)
    colour_type: Optional[MaterialColourType] = None
    colours: List[str] = Field(default_factory=list, max_length=15)
    dominant_colour: Optional[str] = Field(default=None, max_length=60)
    background_colour: Optional[str] = Field(default=None, max_length=60)

    @field_validator("colours")
    @classmethod
    def validate_colours(cls, value: List[str]) -> List[str]:
        cleaned: List[str] = []
        allowed_lower = {c.lower(): c for c in MATERIAL_COLOURS}
        allowed_lower["pure white"] = "Pure White"
        for item in value:
            s = item.strip()
            if not s:
                continue
            canonical = allowed_lower.get(s.lower())
            if canonical is None:
                raise ValueError(f"Unsupported colour: {s}")
            if canonical not in cleaned:
                cleaned.append(canonical)
        return cleaned

    @field_validator("dominant_colour", "background_colour")
    @classmethod
    def validate_single_colour_field(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        s = value.strip()
        if not s:
            return None
        allowed_lower = {c.lower(): c for c in MATERIAL_COLOURS}
        allowed_lower["pure white"] = "Pure White"
        canonical = allowed_lower.get(s.lower())
        if canonical is None:
            raise ValueError(f"Unsupported colour: {s}")
        return canonical

    @field_validator("location")
    @classmethod
    def validate_location_not_blank(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Location is required.")
        return cleaned

    @field_validator("description")
    @classmethod
    def normalize_description(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = value.strip()
        return cleaned or None


class CircularMaterialUpdateRequest(BaseModel):
    description: Optional[str] = Field(default=None, max_length=1000)
    available_quantity: Optional[float] = Field(default=None, ge=0)
    status: Optional[MaterialManageStatusType] = None
    colour_type: Optional[MaterialColourType] = None
    colours: Optional[List[str]] = Field(default=None, max_length=15)
    dominant_colour: Optional[str] = Field(default=None, max_length=60)
    background_colour: Optional[str] = Field(default=None, max_length=60)

    @field_validator("colours")
    @classmethod
    def validate_update_colours(cls, value: Optional[List[str]]) -> Optional[List[str]]:
        if value is None:
            return None
        allowed_lower = {c.lower(): c for c in MATERIAL_COLOURS}
        allowed_lower["pure white"] = "Pure White"
        cleaned: List[str] = []
        for item in value:
            s = item.strip()
            if not s:
                continue
            canonical = allowed_lower.get(s.lower())
            if canonical is None:
                raise ValueError(f"Unsupported colour: {s}")
            if canonical not in cleaned:
                cleaned.append(canonical)
        return cleaned

    @field_validator("dominant_colour", "background_colour")
    @classmethod
    def validate_update_single_colour(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        s = value.strip()
        if not s:
            return None
        allowed_lower = {c.lower(): c for c in MATERIAL_COLOURS}
        allowed_lower["pure white"] = "Pure White"
        canonical = allowed_lower.get(s.lower())
        if canonical is None:
            raise ValueError(f"Unsupported colour: {s}")
        return canonical

    @field_validator("description")
    @classmethod
    def normalize_update_description(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        return value.strip()


class CircularMaterialResponse(BaseModel):
    id: str
    artisan_id: str
    material_category: str
    quantity: float
    original_quantity: float
    unit: str
    condition: str
    location: str
    description: Optional[str] = None
    image_url: Optional[str] = None
    image_urls: List[str] = Field(default_factory=list)
    available_quantity: float
    reserved_quantity: float = 0.0
    status: str
    is_owner: bool = True
    is_demo: bool = False
    contributor_name: Optional[str] = None
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    pincode: Optional[str] = None
    locality: Optional[str] = None
    sub_locality: Optional[str] = None
    city: Optional[str] = None
    state: Optional[str] = None
    colour_type: Optional[str] = None
    colours: List[str] = Field(default_factory=list)
    dominant_colour: Optional[str] = None
    background_colour: Optional[str] = None
    declaration_note: str = (
        "Material condition and quantity are declared by the artisan and are not independently certified by HastKala."
    )
    created_at: str
    updated_at: str


class CircularMaterialCreateResponse(BaseModel):
    success: bool = True
    message: str = "Material reported successfully."
    material: CircularMaterialResponse


class CircularMaterialUpdateResponse(BaseModel):
    success: bool = True
    message: str = "Material updated successfully."
    material: CircularMaterialResponse


class CircularMaterialDeleteResponse(BaseModel):
    success: bool = True
    message: str = "Material report deleted."


class CircularMaterialListResponse(BaseModel):
    materials: List[CircularMaterialResponse]
    total: int
    has_more: bool = False


class PoolContributorItem(BaseModel):
    contributor_label: str
    available_quantity: float
    unit: str
    condition: str
    general_location: str
    colour_type: Optional[str] = None
    colours: List[str] = Field(default_factory=list)
    dominant_colour: Optional[str] = None
    background_colour: Optional[str] = None
    updated_at: str


class MaterialPoolSummary(BaseModel):
    pool_id: str
    material_category: str
    area: str
    condition: str
    unit: str
    colour_type: Optional[str] = None
    colours: List[str] = Field(default_factory=list)
    dominant_colour: Optional[str] = None
    total_available_quantity: float
    contributor_count: int
    listing_count: int
    condition_distribution: dict[str, int]
    last_updated_at: str
    contributors_preview: List[PoolContributorItem] = Field(default_factory=list)
    is_demo: bool = False
    aggregation_note: str = (
        "Digital Pool — materials remain with their respective artisans."
    )


class MaterialPoolListResponse(BaseModel):
    pools: List[MaterialPoolSummary]
    total: int


class MaterialPoolDetailResponse(BaseModel):
    pool: MaterialPoolSummary
    contributors: List[PoolContributorItem]


# ─── Feature 04: Nearby Material Exchange & Requests ─────────────────────────


class NearbyMaterialItem(BaseModel):
    id: str
    material_category: str
    original_quantity: float
    available_quantity: float
    unit: str
    condition: str
    general_location: str
    locality: str = ""
    sub_locality: Optional[str] = None
    pincode: Optional[str] = None
    city: Optional[str] = None
    state: Optional[str] = None
    distance_km: Optional[float] = None
    colour_type: Optional[str] = None
    colours: List[str] = Field(default_factory=list)
    dominant_colour: Optional[str] = None
    background_colour: Optional[str] = None
    description: Optional[str] = None
    image_url: Optional[str] = None
    image_urls: List[str] = Field(default_factory=list)
    status: str
    is_demo: bool = False
    contributor_name: str
    declaration_note: str = (
        "Material condition and quantity are declared by the artisan and are not independently certified by HastKala."
    )
    created_at: str
    updated_at: str


class NearbyLocalityGroup(BaseModel):
    group_key: str
    locality: str
    pincode: Optional[str] = None
    distance_km: Optional[float] = None
    totals_by_unit: dict[str, float] = Field(default_factory=dict)
    contributor_count: int
    listing_count: int
    category_breakdown: dict[str, int] = Field(default_factory=dict)
    materials: List[NearbyMaterialItem] = Field(default_factory=list)


class NearbyMaterialListResponse(BaseModel):
    materials: List[NearbyMaterialItem]
    groups: List[NearbyLocalityGroup] = Field(default_factory=list)
    total: int
    has_more: bool = False


class ExchangeRequestCreatePayload(BaseModel):
    material_id: str
    requested_quantity: float = Field(..., gt=0)
    message: Optional[str] = Field(default=None, max_length=500)

    @field_validator("message")
    @classmethod
    def normalize_message(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = value.strip()
        return cleaned or None


class ExchangeRequestResponse(BaseModel):
    id: str
    material_id: str
    material_category: str = ""
    general_location: str = ""
    colour_type: Optional[str] = None
    colours: List[str] = Field(default_factory=list)
    dominant_colour: Optional[str] = None
    background_colour: Optional[str] = None
    provider_id: str
    requester_id: str
    provider_name: str = "Artisan"
    requester_name: str = "Artisan"
    requested_quantity: float
    unit: str
    message: Optional[str] = None
    status: str
    is_demo: bool = False
    exchange_id: Optional[str] = None
    created_at: str
    updated_at: str


class ExchangeRequestActionResponse(BaseModel):
    success: bool = True
    message: str
    request: ExchangeRequestResponse
    exchange_id: Optional[str] = None


class ExchangeRequestListResponse(BaseModel):
    requests: List[ExchangeRequestResponse]
    total: int


# ─── Feature 05: Material Exchange Tracking ───────────────────────────────────


class ExchangeTimelineEvent(BaseModel):
    status: str
    label: str
    actor_role: str
    note: Optional[str] = None
    timestamp: str


class MaterialExchangeResponse(BaseModel):
    id: str
    request_id: str
    material_id: str
    material_category: str
    agreed_quantity: float
    unit: str
    general_location: str
    provider_id: str
    requester_id: str
    provider_name: str = "Artisan"
    requester_name: str = "Artisan"
    other_artisan_name: str = "Artisan"
    user_role: str = "provider"
    status: str
    status_label: str
    provider_confirmed_handover: bool
    requester_confirmed_receipt: bool
    handover_note: Optional[str] = None
    issue_description: Optional[str] = None
    timeline: List[ExchangeTimelineEvent] = Field(default_factory=list)
    is_demo: bool = False
    created_at: str
    updated_at: str


class MaterialExchangeListResponse(BaseModel):
    exchanges: List[MaterialExchangeResponse]
    total: int


class ExchangeHandoverPayload(BaseModel):
    action: Literal["plan_handover", "mark_handed_over"]
    note: Optional[str] = Field(default=None, max_length=500)


class ExchangeConfirmReceiptPayload(BaseModel):
    note: Optional[str] = Field(default=None, max_length=500)


class ExchangeCancelPayload(BaseModel):
    reason: Optional[str] = Field(default=None, max_length=500)


class ExchangeReportIssuePayload(BaseModel):
    description: str = Field(..., min_length=1, max_length=1000)


class MaterialExchangeActionResponse(BaseModel):
    success: bool = True
    message: str
    exchange: MaterialExchangeResponse


# ─── Feature 06: Textile Waste Impact Dashboard ───────────────────────────────


class UnitQuantityTotal(BaseModel):
    unit: str
    total_quantity: float


class CategoryImpactItem(BaseModel):
    material_category: str
    unit: str
    total_quantity: float
    exchange_count: int


class MonthlyImpactItem(BaseModel):
    month: str
    unit: str
    total_quantity: float
    exchange_count: int


class ArtisanImpactResponse(BaseModel):
    completed_exchanges: int
    materials_reused: List[UnitQuantityTotal]
    materials_shared: List[UnitQuantityTotal]
    materials_received: List[UnitQuantityTotal]
    categories: List[CategoryImpactItem]
    has_demo_data: bool = False
    methodology_note: str = (
        "Calculated strictly from confirmed Completed exchanges using final agreed quantities. "
        "Incompatible units (kg, grams, metres, pieces) are reported separately."
    )


class CategoryBreakdownResponse(BaseModel):
    categories: List[CategoryImpactItem]
    total_completed_exchanges: int


class MonthlyImpactResponse(BaseModel):
    monthly: List[MonthlyImpactItem]
    total_completed_exchanges: int


class LocalityImpactItem(BaseModel):
    locality: str
    exchange_count: int


class PlatformImpactResponse(BaseModel):
    total_completed_exchanges: int
    participating_artisans: int
    categories_exchanged_count: int
    materials_reused: List[UnitQuantityTotal]
    top_categories: List[CategoryImpactItem]
    geographic_distribution: List[LocalityImpactItem]
    methodology_note: str = (
        "Aggregated strictly from confirmed Completed exchanges across the platform. "
        "Units are never combined across incompatible types."
    )
