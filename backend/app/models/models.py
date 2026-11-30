from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import (
    JSON,
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class User(Base):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    password_hash: Mapped[str] = mapped_column(Text, nullable=False)
    name: Mapped[str] = mapped_column(Text, default="")
    role: Mapped[str] = mapped_column(
        String(32), default="buyer", nullable=False, index=True
    )
    craft: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    business_name: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    phone: Mapped[Optional[str]] = mapped_column(String(32), nullable=True)
    location: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    state: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    email_verified: Mapped[bool] = mapped_column(Boolean, default=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)

    artisan_profile: Mapped[Optional["Artisan"]] = relationship(
        back_populates="user", uselist=False, cascade="all, delete-orphan"
    )


class Artisan(Base):
    __tablename__ = "artisans"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    user_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=True, index=True
    )
    name: Mapped[str] = mapped_column(Text, default="")
    avatar_url: Mapped[str] = mapped_column(Text, default="")
    bio: Mapped[str] = mapped_column(Text, default="")
    craft_specialization: Mapped[str] = mapped_column(Text, default="")
    location: Mapped[str] = mapped_column(Text, default="")
    state: Mapped[str] = mapped_column(Text, default="")
    years_of_experience: Mapped[int] = mapped_column(Integer, default=0)
    craft_story: Mapped[str] = mapped_column(Text, default="")
    contact_email: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    contact_phone: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    website: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    instagram: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    facebook: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    is_verified: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    followers_count: Mapped[int] = mapped_column(Integer, default=0)
    products_count: Mapped[int] = mapped_column(Integer, default=0)
    average_rating: Mapped[float] = mapped_column(Numeric(3, 1), default=0.0)
    total_reviews: Mapped[int] = mapped_column(Integer, default=0)

    user: Mapped[Optional[User]] = relationship(back_populates="artisan_profile")
    stores: Mapped[list["Store"]] = relationship(
        back_populates="artisan", cascade="all, delete-orphan"
    )
    products: Mapped[list["Product"]] = relationship(
        back_populates="artisan", cascade="all, delete-orphan"
    )


class Store(Base):
    __tablename__ = "stores"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    artisan_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("artisans.id", ondelete="CASCADE"), nullable=True, index=True
    )
    name: Mapped[str] = mapped_column(Text, default="")
    slug: Mapped[str] = mapped_column(Text, default="", index=True)
    description: Mapped[str] = mapped_column(Text, default="")
    logo_url: Mapped[str] = mapped_column(Text, default="")
    banner_url: Mapped[str] = mapped_column(Text, default="")
    craft_category: Mapped[str] = mapped_column(Text, default="")
    location: Mapped[str] = mapped_column(Text, default="")
    state: Mapped[str] = mapped_column(Text, default="")
    average_rating: Mapped[float] = mapped_column(Numeric(3, 1), default=0.0)
    total_reviews: Mapped[int] = mapped_column(Integer, default=0)
    total_products: Mapped[int] = mapped_column(Integer, default=0)
    total_sales: Mapped[int] = mapped_column(Integer, default=0)
    total_followers: Mapped[int] = mapped_column(Integer, default=0)
    is_verified: Mapped[bool] = mapped_column(Boolean, default=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow
    )

    artisan: Mapped[Optional[Artisan]] = relationship(back_populates="stores")
    products: Mapped[list["Product"]] = relationship(
        back_populates="store", cascade="all, delete-orphan"
    )


class Product(Base):
    __tablename__ = "products"
    __table_args__ = (
        CheckConstraint("status IN ('pending', 'approved', 'rejected')", name="ck_products_status"),
        CheckConstraint(
            "visibility IN ('private', 'public')", name="ck_products_visibility"
        ),
        Index("idx_products_artisan_id", "artisan_id"),
        Index("idx_products_store_id", "store_id"),
        Index("idx_products_category", "category"),
        Index("idx_products_status", "status"),
        Index("idx_products_visibility", "visibility"),
        Index("idx_products_craft_type", "craft_type"),
    )

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    store_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("stores.id", ondelete="CASCADE"), nullable=True
    )
    artisan_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("artisans.id", ondelete="CASCADE"), nullable=True
    )
    name: Mapped[str] = mapped_column(Text, default="")
    description: Mapped[str] = mapped_column(Text, default="")
    price: Mapped[float] = mapped_column(Numeric(10, 2), default=0)
    discount_price: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)
    original_price: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)
    category: Mapped[str] = mapped_column(Text, default="", index=True)
    subcategory: Mapped[str] = mapped_column(Text, default="")
    image_urls: Mapped[list] = mapped_column(JSON, default=list)
    variants: Mapped[list] = mapped_column(JSON, default=list)
    stock_quantity: Mapped[int] = mapped_column(Integer, default=0)
    is_published: Mapped[bool] = mapped_column(Boolean, default=True)
    is_featured: Mapped[bool] = mapped_column(Boolean, default=False)
    craft_type: Mapped[Optional[str]] = mapped_column(Text, nullable=True, index=True)
    material: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    color: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    artisan_name: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    location: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    craft_story: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    making_time: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    weight: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    dimensions: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    shipping_info: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    tags: Mapped[list] = mapped_column(JSON, default=list)
    average_rating: Mapped[float] = mapped_column(Numeric(3, 1), default=0.0)
    total_reviews: Mapped[int] = mapped_column(Integer, default=0)
    total_sales: Mapped[int] = mapped_column(Integer, default=0)
    views: Mapped[int] = mapped_column(Integer, default=0)
    status: Mapped[str] = mapped_column(String(16), default="pending")
    visibility: Mapped[str] = mapped_column(String(16), default="private")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow
    )

    artisan: Mapped[Optional[Artisan]] = relationship(back_populates="products")
    store: Mapped[Optional[Store]] = relationship(back_populates="products")


class B2BRequirement(Base):
    __tablename__ = "b2b_requirements"
    __table_args__ = (
        CheckConstraint(
            "status IN ('draft', 'active', 'fulfilled', 'closed')",
            name="ck_b2b_requirements_status",
        ),
        Index("idx_b2b_requirements_buyer_id", "buyer_id"),
        Index("idx_b2b_requirements_status", "status"),
    )

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    buyer_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=True, index=True
    )
    title: Mapped[str] = mapped_column(Text, default="")
    description: Mapped[str] = mapped_column(Text, default="")
    category: Mapped[str] = mapped_column(Text, default="")
    material: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    craft_type: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    quantity: Mapped[int] = mapped_column(Integer, default=0)
    budget_min: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)
    budget_max: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)
    delivery_location: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    deadline: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
    customization: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16), default="active")
    enquiries_count: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow
    )


class B2BEnquiry(Base):
    __tablename__ = "b2b_enquiries"
    __table_args__ = (
        CheckConstraint(
            "status IN ('pending', 'replied', 'accepted', 'rejected', 'closed')",
            name="ck_b2b_enquiries_status",
        ),
        Index("idx_b2b_enquiries_buyer_id", "buyer_id"),
        Index("idx_b2b_enquiries_artisan_id", "artisan_id"),
        Index("idx_b2b_enquiries_product_id", "product_id"),
        Index("idx_b2b_enquiries_status", "status"),
    )

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    buyer_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=True, index=True
    )
    buyer_name: Mapped[str] = mapped_column(Text, default="")
    artisan_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("artisans.id", ondelete="SET NULL"), nullable=True
    )
    product_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("products.id", ondelete="SET NULL"), nullable=True
    )
    requirement_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("b2b_requirements.id", ondelete="SET NULL"), nullable=True
    )
    message: Mapped[str] = mapped_column(Text, default="")
    quantity: Mapped[int] = mapped_column(Integer, default=0)
    budget: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)
    delivery_location: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    deadline: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
    customization: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16), default="pending")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow
    )


class B2BQuote(Base):
    __tablename__ = "b2b_quotes"
    __table_args__ = (
        CheckConstraint(
            "status IN ('pending', 'accepted', 'rejected', 'expired')",
            name="ck_b2b_quotes_status",
        ),
        Index("idx_b2b_quotes_enquiry_id", "enquiry_id"),
        Index("idx_b2b_quotes_artisan_id", "artisan_id"),
    )

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    enquiry_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("b2b_enquiries.id", ondelete="CASCADE"), nullable=True
    )
    artisan_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("artisans.id", ondelete="SET NULL"), nullable=True
    )
    quantity: Mapped[int] = mapped_column(Integer, default=0)
    price_per_piece: Mapped[float] = mapped_column(Numeric(10, 2), default=0)
    lead_time_days: Mapped[int] = mapped_column(Integer, default=0)
    message: Mapped[str] = mapped_column(Text, default="")
    status: Mapped[str] = mapped_column(String(16), default="pending")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow
    )


class B2BOrder(Base):
    __tablename__ = "b2b_orders"
    __table_args__ = (
        CheckConstraint(
            "status IN ('enquiry', 'quote', 'confirmed', 'production', 'ready', 'shipped', 'delivered', 'cancelled')",
            name="ck_b2b_orders_status",
        ),
        Index("idx_b2b_orders_buyer_id", "buyer_id"),
        Index("idx_b2b_orders_artisan_id", "artisan_id"),
        Index("idx_b2b_orders_status", "status"),
    )

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    buyer_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=True, index=True
    )
    artisan_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("artisans.id", ondelete="SET NULL"), nullable=True
    )
    product_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("products.id", ondelete="SET NULL"), nullable=True
    )
    quote_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("b2b_quotes.id", ondelete="SET NULL"), nullable=True
    )
    enquiry_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("b2b_enquiries.id", ondelete="SET NULL"), nullable=True
    )
    product_name: Mapped[str] = mapped_column(Text, default="")
    quantity: Mapped[int] = mapped_column(Integer, default=0)
    price_per_piece: Mapped[float] = mapped_column(Numeric(10, 2), default=0)
    total_amount: Mapped[float] = mapped_column(Numeric(12, 2), default=0)
    lead_time_days: Mapped[int] = mapped_column(Integer, default=0)
    delivery_location: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16), default="enquiry")
    artisan_message: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow
    )


class B2BSavedArtisan(Base):
    __tablename__ = "b2b_saved_artisans"
    __table_args__ = (
        UniqueConstraint("buyer_id", "artisan_id", name="uq_b2b_saved_buyer_artisan"),
        Index("idx_b2b_saved_buyer_id", "buyer_id"),
        Index("idx_b2b_saved_artisan_id", "artisan_id"),
    )

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    buyer_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=True, index=True
    )
    artisan_id: Mapped[Optional[str]] = mapped_column(
        String(64), ForeignKey("artisans.id", ondelete="CASCADE"), nullable=True, index=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)

    artisan: Mapped[Optional[Artisan]] = relationship()


class EmailOTP(Base):
    __tablename__ = "email_otps"
    __table_args__ = (
        Index("idx_email_otps_email_purpose", "email", "purpose"),
    )

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    email: Mapped[str] = mapped_column(String(255), index=True, nullable=False)
    # HMAC-SHA256 hash of the OTP (never store plaintext)
    code: Mapped[str] = mapped_column(String(128), nullable=False)
    purpose: Mapped[str] = mapped_column(String(32), default="password_reset")
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    used: Mapped[bool] = mapped_column(Boolean, default=False)
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
