"""otp columns: hash length + attempts

Revision ID: 0002_otp_hardening
Revises: 0001_initial
Create Date: 2026-11-09

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "0002_otp_hardening"
down_revision: Union[str, None] = "0001_initial"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # Store HMAC-SHA256 hex (64 chars) — widen column
    op.alter_column(
        "email_otps",
        "code",
        existing_type=sa.String(16),
        type_=sa.String(128),
        existing_nullable=False,
    )
    # Attempt counter for max-5 verification tries
    op.add_column(
        "email_otps",
        sa.Column("attempts", sa.Integer(), nullable=False, server_default="0"),
    )
    op.create_index(
        "idx_email_otps_email_purpose",
        "email_otps",
        ["email", "purpose"],
    )


def downgrade() -> None:
    op.drop_index("idx_email_otps_email_purpose", table_name="email_otps")
    op.drop_column("email_otps", "attempts")
    op.alter_column(
        "email_otps",
        "code",
        existing_type=sa.String(128),
        type_=sa.String(16),
        existing_nullable=False,
    )
