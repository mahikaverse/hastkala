from typing import Dict, List, Literal, Optional

from pydantic import BaseModel, Field, field_validator

from app.schemas.circular_exchange import NearbyMaterialItem


class BuyerCategoryUnitBreakdown(BaseModel):
    material_category: str
    unit: str
    total_quantity: float
    listing_count: int
    seller_count: int
    condition_breakdown: Dict[str, float] = Field(default_factory=dict)
    colour_type_breakdown: Dict[str, float] = Field(default_factory=dict)


class BuyerAreaGroupSummary(BaseModel):
    group_id: str
    group_key: str
    locality: str
    pincode: Optional[str] = None
    distance_km: Optional[float] = None
    contributor_count: int
    listing_count: int
    totals_by_unit: Dict[str, float] = Field(default_factory=dict)
    category_unit_breakdown: List[BuyerCategoryUnitBreakdown] = Field(
        default_factory=list
    )
    condition_breakdown_by_unit: Dict[str, Dict[str, float]] = Field(
        default_factory=dict
    )
    colour_breakdown_by_unit: Dict[str, Dict[str, float]] = Field(
        default_factory=dict
    )
    is_saved: bool = False
    is_demo: bool = False


class BuyerDashboardSummary(BaseModel):
    available_groups_count: int
    nearby_areas_count: int
    total_available_by_unit: Dict[str, float] = Field(default_factory=dict)
    active_negotiations_count: int
    pending_requests_count: int
    confirmed_exchanges_count: int
    cart_items_count: int = 0


class BuyerAreaGroupListResponse(BaseModel):
    dashboard: BuyerDashboardSummary
    groups: List[BuyerAreaGroupSummary]
    total: int


class BuyerAreaGroupDetailResponse(BaseModel):
    group: BuyerAreaGroupSummary
    materials: List[NearbyMaterialItem]
    total: int


class SavedGroupCreatePayload(BaseModel):
    group_key: str
    locality: str
    pincode: Optional[str] = None
    material_category: Optional[str] = None


class SavedGroupResponse(BaseModel):
    id: str
    group_key: str
    locality: str
    pincode: Optional[str] = None
    material_category: Optional[str] = None
    created_at: str


class SavedGroupListResponse(BaseModel):
    saved_groups: List[SavedGroupResponse]
    total: int


# ─── Feature 10: Multi-Seller Bulk Cart & Parent-Child Requests ───────────────


class BulkCartItemCreatePayload(BaseModel):
    material_id: str
    requested_quantity: float = Field(..., gt=0)
    note: Optional[str] = Field(default=None, max_length=400)


class BulkCartItemUpdatePayload(BaseModel):
    requested_quantity: float = Field(..., gt=0)


class BulkCartItemResponse(BaseModel):
    id: str
    material_id: str
    seller_id: str
    seller_name: str
    material_category: str
    requested_quantity: float
    available_quantity: float
    unit: str
    condition: str
    colour_type: Optional[str] = None
    colours: List[str] = Field(default_factory=list)
    locality: str
    pincode: Optional[str] = None
    area_key: str
    image_url: Optional[str] = None
    availability_changed: bool = False
    is_valid: bool = True
    created_at: str
    updated_at: str


class BulkCartAreaGroup(BaseModel):
    area_key: str
    locality: str
    pincode: Optional[str] = None
    material_category: str
    unit: str
    combined_selected_quantity: float
    seller_count: int
    items: List[BulkCartItemResponse]


class BulkCartResponse(BaseModel):
    items: List[BulkCartItemResponse]
    groups: List[BulkCartAreaGroup]
    totals_by_unit: Dict[str, float] = Field(default_factory=dict)
    total_items: int


class BulkCartSubmitPayload(BaseModel):
    material_category: Optional[str] = None
    area_key: Optional[str] = None
    required_quantity: Optional[float] = Field(default=None, gt=0)
    note: Optional[str] = Field(default=None, max_length=500)


class BulkRequestItemResponse(BaseModel):
    id: str
    parent_request_id: str
    seller_id: str
    seller_name: str
    material_id: str
    material_category: str
    locality: str
    pincode: Optional[str] = None
    request_id: Optional[str] = None
    exchange_id: Optional[str] = None
    requested_quantity: float
    accepted_quantity: float = 0.0
    unit: str
    proposed_price: Optional[float] = None
    counter_price: Optional[float] = None
    negotiation_status: str
    buyer_note: Optional[str] = None
    seller_note: Optional[str] = None
    created_at: str
    updated_at: str


class BulkSourcingRequestResponse(BaseModel):
    id: str
    reference_code: str
    buyer_id: str
    material_category: str
    required_quantity: float
    unit: str
    area_key: Optional[str] = None
    locality: Optional[str] = None
    pincode: Optional[str] = None
    matching_available_quantity: float = 0.0
    total_requested_quantity: float = 0.0
    total_accepted_quantity: float = 0.0
    pending_quantity: float = 0.0
    rejected_quantity: float = 0.0
    remaining_quantity: float = 0.0
    sellers_contacted_count: int = 0
    status: str
    is_demo: bool = False
    items: List[BulkRequestItemResponse] = Field(default_factory=list)
    created_at: str
    updated_at: str


class BulkSourcingRequestListResponse(BaseModel):
    requests: List[BulkSourcingRequestResponse]
    total: int


# ─── Feature 09: Buyer Negotiations ───────────────────────────────────────────


class NegotiationMessage(BaseModel):
    sender_role: str
    text: str
    quantity: Optional[float] = None
    price: Optional[float] = None
    timestamp: str


class NegotiationCreatePayload(BaseModel):
    material_id: str
    requested_quantity: float = Field(..., gt=0)
    proposed_price: Optional[float] = Field(default=None, ge=0)
    message: Optional[str] = Field(default=None, max_length=500)
    bulk_request_item_id: Optional[str] = None

    @field_validator("message")
    @classmethod
    def normalize_msg(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        c = v.strip()
        return c or None


NegotiationActionType = Literal[
    "propose",
    "counteroffer",
    "accept",
    "reject",
    "withdraw",
]


class NegotiationActionPayload(BaseModel):
    action: NegotiationActionType
    quantity: Optional[float] = Field(default=None, gt=0)
    price: Optional[float] = Field(default=None, ge=0)
    message: Optional[str] = Field(default=None, max_length=500)


class NegotiationResponse(BaseModel):
    id: str
    buyer_id: str
    seller_id: str
    seller_name: str
    buyer_name: str
    material_id: str
    material_category: str
    available_quantity: float
    unit: str
    condition: str
    colour_type: Optional[str] = None
    colours: List[str] = Field(default_factory=list)
    image_url: Optional[str] = None
    general_location: str
    bulk_request_item_id: Optional[str] = None
    request_id: Optional[str] = None
    exchange_id: Optional[str] = None
    requested_quantity: float
    proposed_price: Optional[float] = None
    counter_quantity: Optional[float] = None
    counter_price: Optional[float] = None
    status: str
    is_buyer: bool = True
    is_demo: bool = False
    messages: List[NegotiationMessage] = Field(default_factory=list)
    created_at: str
    updated_at: str


class NegotiationListResponse(BaseModel):
    negotiations: List[NegotiationResponse]
    total: int
