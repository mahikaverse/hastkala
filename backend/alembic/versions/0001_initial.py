"""initial schema

Revision ID: 0001_initial
Revises:
Create Date: 2026-11-09

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "0001_initial"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "users",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("email", sa.String(255), nullable=False, unique=True),
        sa.Column("password_hash", sa.Text(), nullable=False),
        sa.Column("name", sa.Text(), nullable=True),
        sa.Column("role", sa.String(32), nullable=False, server_default="buyer"),
        sa.Column("craft", sa.Text(), nullable=True),
        sa.Column("business_name", sa.Text(), nullable=True),
        sa.Column("phone", sa.String(32), nullable=True),
        sa.Column("location", sa.Text(), nullable=True),
        sa.Column("state", sa.Text(), nullable=True),
        sa.Column("email_verified", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.create_index("ix_users_email", "users", ["email"], unique=True)
    op.create_index("ix_users_role", "users", ["role"])

    op.create_table(
        "artisans",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("user_id", sa.String(64), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
        sa.Column("name", sa.Text(), nullable=True),
        sa.Column("avatar_url", sa.Text(), nullable=True),
        sa.Column("bio", sa.Text(), nullable=True),
        sa.Column("craft_specialization", sa.Text(), nullable=True),
        sa.Column("location", sa.Text(), nullable=True),
        sa.Column("state", sa.Text(), nullable=True),
        sa.Column("years_of_experience", sa.Integer(), nullable=True),
        sa.Column("craft_story", sa.Text(), nullable=True),
        sa.Column("contact_email", sa.Text(), nullable=True),
        sa.Column("contact_phone", sa.Text(), nullable=True),
        sa.Column("website", sa.Text(), nullable=True),
        sa.Column("instagram", sa.Text(), nullable=True),
        sa.Column("facebook", sa.Text(), nullable=True),
        sa.Column("is_verified", sa.Boolean(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("followers_count", sa.Integer(), nullable=True),
        sa.Column("products_count", sa.Integer(), nullable=True),
        sa.Column("average_rating", sa.Numeric(3, 1), nullable=True),
        sa.Column("total_reviews", sa.Integer(), nullable=True),
    )
    op.create_index("ix_artisans_user_id", "artisans", ["user_id"])

    op.create_table(
        "stores",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("artisan_id", sa.String(64), sa.ForeignKey("artisans.id", ondelete="CASCADE"), nullable=True),
        sa.Column("name", sa.Text(), nullable=True),
        sa.Column("slug", sa.Text(), nullable=True),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("logo_url", sa.Text(), nullable=True),
        sa.Column("banner_url", sa.Text(), nullable=True),
        sa.Column("craft_category", sa.Text(), nullable=True),
        sa.Column("location", sa.Text(), nullable=True),
        sa.Column("state", sa.Text(), nullable=True),
        sa.Column("average_rating", sa.Numeric(3, 1), nullable=True),
        sa.Column("total_reviews", sa.Integer(), nullable=True),
        sa.Column("total_products", sa.Integer(), nullable=True),
        sa.Column("total_sales", sa.Integer(), nullable=True),
        sa.Column("total_followers", sa.Integer(), nullable=True),
        sa.Column("is_verified", sa.Boolean(), nullable=True),
        sa.Column("is_active", sa.Boolean(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.create_index("ix_stores_artisan_id", "stores", ["artisan_id"])
    op.create_index("ix_stores_slug", "stores", ["slug"])

    op.create_table(
        "products",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("store_id", sa.String(64), sa.ForeignKey("stores.id", ondelete="CASCADE"), nullable=True),
        sa.Column("artisan_id", sa.String(64), sa.ForeignKey("artisans.id", ondelete="CASCADE"), nullable=True),
        sa.Column("name", sa.Text(), nullable=True),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("price", sa.Numeric(10, 2), nullable=True),
        sa.Column("discount_price", sa.Numeric(10, 2), nullable=True),
        sa.Column("original_price", sa.Numeric(10, 2), nullable=True),
        sa.Column("category", sa.Text(), nullable=True),
        sa.Column("subcategory", sa.Text(), nullable=True),
        sa.Column("image_urls", sa.JSON(), nullable=True),
        sa.Column("variants", sa.JSON(), nullable=True),
        sa.Column("stock_quantity", sa.Integer(), nullable=True),
        sa.Column("is_published", sa.Boolean(), nullable=True),
        sa.Column("is_featured", sa.Boolean(), nullable=True),
        sa.Column("craft_type", sa.Text(), nullable=True),
        sa.Column("material", sa.Text(), nullable=True),
        sa.Column("color", sa.Text(), nullable=True),
        sa.Column("artisan_name", sa.Text(), nullable=True),
        sa.Column("location", sa.Text(), nullable=True),
        sa.Column("craft_story", sa.Text(), nullable=True),
        sa.Column("making_time", sa.Text(), nullable=True),
        sa.Column("weight", sa.Text(), nullable=True),
        sa.Column("dimensions", sa.Text(), nullable=True),
        sa.Column("shipping_info", sa.Text(), nullable=True),
        sa.Column("tags", sa.JSON(), nullable=True),
        sa.Column("average_rating", sa.Numeric(3, 1), nullable=True),
        sa.Column("total_reviews", sa.Integer(), nullable=True),
        sa.Column("total_sales", sa.Integer(), nullable=True),
        sa.Column("views", sa.Integer(), nullable=True),
        sa.Column("status", sa.String(16), nullable=True),
        sa.Column("visibility", sa.String(16), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint("status IN ('pending', 'approved', 'rejected')", name="ck_products_status"),
        sa.CheckConstraint("visibility IN ('private', 'public')", name="ck_products_visibility"),
    )
    op.create_index("idx_products_artisan_id", "products", ["artisan_id"])
    op.create_index("idx_products_store_id", "products", ["store_id"])
    op.create_index("idx_products_category", "products", ["category"])
    op.create_index("idx_products_status", "products", ["status"])
    op.create_index("idx_products_visibility", "products", ["visibility"])
    op.create_index("idx_products_craft_type", "products", ["craft_type"])

    op.create_table(
        "b2b_requirements",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("buyer_id", sa.String(64), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
        sa.Column("title", sa.Text(), nullable=True),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("category", sa.Text(), nullable=True),
        sa.Column("material", sa.Text(), nullable=True),
        sa.Column("craft_type", sa.Text(), nullable=True),
        sa.Column("quantity", sa.Integer(), nullable=True),
        sa.Column("budget_min", sa.Numeric(10, 2), nullable=True),
        sa.Column("budget_max", sa.Numeric(10, 2), nullable=True),
        sa.Column("delivery_location", sa.Text(), nullable=True),
        sa.Column("deadline", sa.DateTime(timezone=True), nullable=True),
        sa.Column("customization", sa.Text(), nullable=True),
        sa.Column("status", sa.String(16), nullable=True),
        sa.Column("enquiries_count", sa.Integer(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint(
            "status IN ('draft', 'active', 'fulfilled', 'closed')",
            name="ck_b2b_requirements_status",
        ),
    )
    op.create_index("idx_b2b_requirements_buyer_id", "b2b_requirements", ["buyer_id"])
    op.create_index("idx_b2b_requirements_status", "b2b_requirements", ["status"])

    op.create_table(
        "b2b_enquiries",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("buyer_id", sa.String(64), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
        sa.Column("buyer_name", sa.Text(), nullable=True),
        sa.Column("artisan_id", sa.String(64), sa.ForeignKey("artisans.id", ondelete="SET NULL"), nullable=True),
        sa.Column("product_id", sa.String(64), sa.ForeignKey("products.id", ondelete="SET NULL"), nullable=True),
        sa.Column("requirement_id", sa.String(64), sa.ForeignKey("b2b_requirements.id", ondelete="SET NULL"), nullable=True),
        sa.Column("message", sa.Text(), nullable=True),
        sa.Column("quantity", sa.Integer(), nullable=True),
        sa.Column("budget", sa.Numeric(10, 2), nullable=True),
        sa.Column("delivery_location", sa.Text(), nullable=True),
        sa.Column("deadline", sa.DateTime(timezone=True), nullable=True),
        sa.Column("customization", sa.Text(), nullable=True),
        sa.Column("status", sa.String(16), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint(
            "status IN ('pending', 'replied', 'accepted', 'rejected', 'closed')",
            name="ck_b2b_enquiries_status",
        ),
    )
    op.create_index("idx_b2b_enquiries_buyer_id", "b2b_enquiries", ["buyer_id"])
    op.create_index("idx_b2b_enquiries_artisan_id", "b2b_enquiries", ["artisan_id"])
    op.create_index("idx_b2b_enquiries_product_id", "b2b_enquiries", ["product_id"])
    op.create_index("idx_b2b_enquiries_status", "b2b_enquiries", ["status"])

    op.create_table(
        "b2b_quotes",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("enquiry_id", sa.String(64), sa.ForeignKey("b2b_enquiries.id", ondelete="CASCADE"), nullable=True),
        sa.Column("artisan_id", sa.String(64), sa.ForeignKey("artisans.id", ondelete="SET NULL"), nullable=True),
        sa.Column("quantity", sa.Integer(), nullable=True),
        sa.Column("price_per_piece", sa.Numeric(10, 2), nullable=True),
        sa.Column("lead_time_days", sa.Integer(), nullable=True),
        sa.Column("message", sa.Text(), nullable=True),
        sa.Column("status", sa.String(16), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint(
            "status IN ('pending', 'accepted', 'rejected', 'expired')",
            name="ck_b2b_quotes_status",
        ),
    )
    op.create_index("idx_b2b_quotes_enquiry_id", "b2b_quotes", ["enquiry_id"])
    op.create_index("idx_b2b_quotes_artisan_id", "b2b_quotes", ["artisan_id"])

    op.create_table(
        "b2b_orders",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("buyer_id", sa.String(64), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
        sa.Column("artisan_id", sa.String(64), sa.ForeignKey("artisans.id", ondelete="SET NULL"), nullable=True),
        sa.Column("product_id", sa.String(64), sa.ForeignKey("products.id", ondelete="SET NULL"), nullable=True),
        sa.Column("quote_id", sa.String(64), sa.ForeignKey("b2b_quotes.id", ondelete="SET NULL"), nullable=True),
        sa.Column("enquiry_id", sa.String(64), sa.ForeignKey("b2b_enquiries.id", ondelete="SET NULL"), nullable=True),
        sa.Column("product_name", sa.Text(), nullable=True),
        sa.Column("quantity", sa.Integer(), nullable=True),
        sa.Column("price_per_piece", sa.Numeric(10, 2), nullable=True),
        sa.Column("total_amount", sa.Numeric(12, 2), nullable=True),
        sa.Column("lead_time_days", sa.Integer(), nullable=True),
        sa.Column("delivery_location", sa.Text(), nullable=True),
        sa.Column("status", sa.String(16), nullable=True),
        sa.Column("artisan_message", sa.Text(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint(
            "status IN ('enquiry', 'quote', 'confirmed', 'production', 'ready', 'shipped', 'delivered', 'cancelled')",
            name="ck_b2b_orders_status",
        ),
    )
    op.create_index("idx_b2b_orders_buyer_id", "b2b_orders", ["buyer_id"])
    op.create_index("idx_b2b_orders_artisan_id", "b2b_orders", ["artisan_id"])
    op.create_index("idx_b2b_orders_status", "b2b_orders", ["status"])

    op.create_table(
        "b2b_saved_artisans",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("buyer_id", sa.String(64), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
        sa.Column("artisan_id", sa.String(64), sa.ForeignKey("artisans.id", ondelete="CASCADE"), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
        sa.UniqueConstraint("buyer_id", "artisan_id", name="uq_b2b_saved_buyer_artisan"),
    )
    op.create_index("idx_b2b_saved_buyer_id", "b2b_saved_artisans", ["buyer_id"])
    op.create_index("idx_b2b_saved_artisan_id", "b2b_saved_artisans", ["artisan_id"])

    op.create_table(
        "email_otps",
        sa.Column("id", sa.String(64), primary_key=True),
        sa.Column("email", sa.String(255), nullable=False),
        sa.Column("code", sa.String(16), nullable=False),
        sa.Column("purpose", sa.String(32), nullable=True),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("used", sa.Boolean(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.create_index("ix_email_otps_email", "email_otps", ["email"])


def downgrade() -> None:
    op.drop_table("email_otps")
    op.drop_table("b2b_saved_artisans")
    op.drop_table("b2b_orders")
    op.drop_table("b2b_quotes")
    op.drop_table("b2b_enquiries")
    op.drop_table("b2b_requirements")
    op.drop_table("products")
    op.drop_table("stores")
    op.drop_table("artisans")
    op.drop_table("users")
