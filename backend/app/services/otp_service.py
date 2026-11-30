"""OTP generation, hashing, rate-limit and verification helpers."""

import hashlib
import hmac
import logging
import secrets
from datetime import datetime, timedelta, timezone
from typing import Optional, Tuple

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models import EmailOTP, User

logger = logging.getLogger("rackai.otp")

MAX_ATTEMPTS = settings.OTP_MAX_ATTEMPTS
RESEND_COOLDOWN_SECONDS = settings.OTP_RESEND_COOLDOWN_SECONDS


def _now() -> datetime:
    return datetime.now(timezone.utc)


def generate_otp() -> str:
    """Cryptographically secure numeric OTP of configured length."""
    length = max(4, min(12, settings.OTP_LENGTH))
    # secrets.randbelow → uniform in [0, 10^length)
    upper = 10 ** length
    return f"{secrets.randbelow(upper):0{length}d}"


def hash_otp(email: str, purpose: str, code: str) -> str:
    """HMAC-SHA256 of the OTP bound to email+purpose (never store plaintext)."""
    msg = f"{email.lower()}|{purpose}|{code}".encode("utf-8")
    key = settings.JWT_SECRET_KEY.encode("utf-8")
    return hmac.new(key, msg, hashlib.sha256).hexdigest()


def verify_otp_hash(email: str, purpose: str, code: str, code_hash: str) -> bool:
    expected = hash_otp(email, purpose, code)
    return hmac.compare_digest(expected, code_hash or "")


def cleanup_expired_otps(db: Session, email: Optional[str] = None) -> None:
    """Delete expired or used OTP rows (housekeeping)."""
    q = delete(EmailOTP).where(
        (EmailOTP.expires_at < _now()) | (EmailOTP.used.is_(True))
    )
    if email:
        q = q.where(EmailOTP.email == email)
    db.execute(q)


def last_otp_age_seconds(db: Session, email: str, purpose: str) -> Optional[float]:
    row = db.scalar(
        select(EmailOTP)
        .where(EmailOTP.email == email, EmailOTP.purpose == purpose)
        .order_by(EmailOTP.created_at.desc())
        .limit(1)
    )
    if row is None:
        return None
    created = row.created_at
    if created.tzinfo is None:
        created = created.replace(tzinfo=timezone.utc)
    return (_now() - created).total_seconds()


def issue_otp(db: Session, email: str, purpose: str) -> Tuple[Optional[str], Optional[str]]:
    """
    Create and store a hashed OTP. Returns (otp, error).
    Enforces 60s resend cooldown and cleans expired rows.
    """
    email = (email or "").strip().lower()
    cleanup_expired_otps(db, email=email)

    age = last_otp_age_seconds(db, email, purpose)
    if age is not None and age < RESEND_COOLDOWN_SECONDS:
        wait = int(RESEND_COOLDOWN_SECONDS - age)
        return None, f"Please wait {wait}s before requesting another code."

    code = generate_otp()
    now = _now()
    db.add(
        EmailOTP(
            id=f"otp_{secrets.token_hex(16)}",
            email=email,
            code=hash_otp(email, purpose, code),
            purpose=purpose,
            expires_at=now + timedelta(minutes=settings.OTP_EXPIRY_MINUTES),
            used=False,
            attempts=0,
            created_at=now,
        )
    )
    db.commit()
    # Never log the plaintext OTP outside DEBUG
    if settings.DEBUG:
        logger.info("[OTP-DEBUG] %s for %s: %s", purpose, email, code)
    else:
        logger.info("[OTP] issued %s for %s", purpose, email)
    return code, None


def consume_otp(
    db: Session,
    email: str,
    purpose: str,
    code: str,
) -> Tuple[bool, str]:
    """
    Verify + single-use consume an OTP.
    Returns (ok, message). Increments attempts; locks after MAX_ATTEMPTS.
    """
    email = (email or "").strip().lower()
    code = (code or "").strip()
    if not code:
        return False, "OTP is required."

    row = db.scalar(
        select(EmailOTP)
        .where(
            EmailOTP.email == email,
            EmailOTP.purpose == purpose,
            EmailOTP.used.is_(False),
        )
        .order_by(EmailOTP.created_at.desc())
        .limit(1)
    )
    if row is None:
        return False, "Invalid or expired OTP."

    expires = row.expires_at
    if expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    if expires < _now():
        row.used = True
        db.commit()
        return False, "OTP expired. Please request a new one."

    if (row.attempts or 0) >= MAX_ATTEMPTS:
        row.used = True
        db.commit()
        return False, "Too many attempts. Please request a new OTP."

    if not verify_otp_hash(email, purpose, code, row.code):
        row.attempts = (row.attempts or 0) + 1
        db.commit()
        remaining = MAX_ATTEMPTS - row.attempts
        if remaining <= 0:
            row.used = True
            db.commit()
            return False, "Too many attempts. Please request a new OTP."
        return False, f"Invalid OTP. {remaining} attempt(s) remaining."

    # Success → single-use
    row.used = True
    db.commit()
    return True, "OK"


def require_user(db: Session, email: str) -> Optional[User]:
    return db.scalar(select(User).where(User.email == (email or "").strip().lower()))
