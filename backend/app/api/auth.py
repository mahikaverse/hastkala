import logging
import re
import uuid
from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    get_current_user,
    hash_password,
    verify_password,
)
from app.models import User
from app.services.email_templates import otp_email_template
from app.services.email_service import EmailSendError, send_otp_email, send_mail
from app.services.otp_service import (
    consume_otp,
    issue_otp,
    require_user,
)

logger = logging.getLogger("rackai.api.auth")

router = APIRouter(prefix="/api/auth", tags=["auth"])

PASSWORD_MIN_LEN = 8

# Generic message used for forgot-password (never leak account existence)
GENERIC_OTP_MSG = "If the account exists, a verification code was sent."


class RegisterRequest(BaseModel):
    name: str
    email: str
    password: str
    role: str = "artisan"
    craft: Optional[str] = None
    business_name: Optional[str] = None
    phone: Optional[str] = None


class LoginRequest(BaseModel):
    email: str
    password: str


class RefreshRequest(BaseModel):
    refresh_token: str


class ForgotPasswordRequest(BaseModel):
    email: str


class ResetPasswordRequest(BaseModel):
    email: str
    otp: str
    new_password: str


class VerifyEmailRequest(BaseModel):
    email: str
    otp: str


class RequestOtpRequest(BaseModel):
    email: str
    purpose: str = "email_verification"  # or password_reset


class UserOut(BaseModel):
    id: str
    email: str
    name: str
    role: str
    craft: Optional[str] = None
    business_name: Optional[str] = None
    phone: Optional[str] = None
    location: Optional[str] = None
    state: Optional[str] = None
    email_verified: bool = True
    created_at: datetime


def _normalize_role(role: str) -> str:
    r = (role or "").strip().lower()
    if r in ("artisan", "seller"):
        return "artisan"
    if r in ("b2b_seller", "b2bseller", "b2b"):
        return "b2b_seller"
    return "buyer"


def _clean_email(email: str) -> str:
    return (email or "").strip().lower()


def _valid_email(email: str) -> bool:
    return bool(re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", email))


def _user_out(user: User) -> dict:
    return {
        "id": user.id,
        "email": user.email,
        "name": user.name,
        "role": user.role,
        "craft": user.craft,
        "business_name": user.business_name,
        "phone": user.phone,
        "location": user.location,
        "state": user.state,
        "email_verified": user.email_verified,
        "created_at": user.created_at.isoformat() if user.created_at else None,
        "user_metadata": {
            "name": user.name,
            "role": user.role,
            "craft": user.craft,
            "business_name": user.business_name,
            "phone": user.phone,
            "location": user.location,
            "state": user.state,
        },
    }


def _token_response(user: User) -> dict:
    return {
        "access_token": create_access_token(user.id),
        "refresh_token": create_refresh_token(user.id),
        "token_type": "bearer",
        "user": _user_out(user),
        "role": user.role,
        "name": user.name,
        "user_id": user.id,
        "email": user.email,
    }


def _send_or_raise(email: str, purpose: str, code: str, name: str = "") -> None:
    try:
        send_otp_email(email, purpose, code, name=name)
    except EmailSendError as e:
        logger.error("OTP email failed for %s: %s", email, e)
        raise HTTPException(
            status_code=502,
            detail="Could not send verification email. Please try again later.",
        )


def _issue_and_send(
    db: Session,
    email: str,
    purpose: str,
    name: str = "",
    generic_message: bool = False,
) -> dict:
    """Issue OTP + SMTP send. Cooldown/rate-limit handled inside issue_otp."""
    code, err = issue_otp(db, email, purpose)
    if err:
        # Rate limited — still return 200-style generic for forgot-password
        if generic_message:
            return {"success": True, "message": GENERIC_OTP_MSG, "cooldown": True}
        raise HTTPException(status_code=429, detail=err)
    _send_or_raise(email, purpose, code, name=name)
    if generic_message:
        return {"success": True, "message": GENERIC_OTP_MSG}
    return {"success": True, "message": "OTP sent to your email."}


# ─────────────────────────── Auth endpoints ───────────────────────────


@router.post("/register")
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    email = _clean_email(payload.email)
    if not _valid_email(email):
        raise HTTPException(status_code=400, detail="Invalid email address.")
    if len(payload.password or "") < PASSWORD_MIN_LEN:
        raise HTTPException(
            status_code=400,
            detail=f"Password must be at least {PASSWORD_MIN_LEN} characters.",
        )

    existing = db.scalar(select(User).where(User.email == email))
    if existing:
        if existing.email_verified:
            raise HTTPException(
                status_code=400,
                detail="An account with this email already exists. Please login instead.",
            )
        # Unverified leftover → allow re-register (resend OTP path)
        existing.name = (payload.name or "").strip()
        existing.password_hash = hash_password(payload.password)
        existing.role = _normalize_role(payload.role)
        existing.craft = payload.craft
        existing.business_name = payload.business_name
        existing.phone = payload.phone
        db.commit()
        user = existing
    else:
        user = User(
            id=str(uuid.uuid4()),
            email=email,
            password_hash=hash_password(payload.password),
            name=(payload.name or "").strip(),
            role=_normalize_role(payload.role),
            craft=payload.craft,
            business_name=payload.business_name,
            phone=payload.phone,
            email_verified=False,  # must verify OTP before login
        )
        db.add(user)
        db.commit()
        db.refresh(user)

    logger.info("Registered user %s with role %s (pending verification)", email, user.role)
    result = _issue_and_send(db, email, "email_verification", name=user.name)
    return {
        "success": True,
        "needs_verification": True,
        "user_id": user.id,
        "email": user.email,
        "role": user.role,
        "name": user.name,
        **result,
    }


@router.post("/login")
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    email = _clean_email(payload.email)
    user = db.scalar(select(User).where(User.email == email))
    if user is None or not verify_password(user.password_hash, payload.password or ""):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password.",
        )
    if not user.is_active:
        raise HTTPException(status_code=403, detail="Account is disabled.")
    if not user.email_verified:
        raise HTTPException(
            status_code=403,
            detail="Email is not confirmed yet. Please verify your email.",
        )
    logger.info(f"User {email} logged in")
    return _token_response(user)


@router.post("/refresh")
def refresh(payload: RefreshRequest, db: Session = Depends(get_db)):
    data = decode_token(payload.refresh_token)
    if data is None or data.get("type") != "refresh":
        raise HTTPException(status_code=401, detail="Invalid refresh token.")
    user = db.get(User, data.get("sub"))
    if user is None or not user.is_active:
        raise HTTPException(status_code=401, detail="User not found.")
    return _token_response(user)


@router.post("/logout")
def logout():
    # JWT is stateless — client discards tokens. Endpoint kept for contract.
    return {"success": True, "message": "Logged out"}


@router.get("/me")
def me(user: User = Depends(get_current_user)):
    return {"success": True, "user": _user_out(user)}


@router.post("/request-otp")
def request_otp(payload: RequestOtpRequest, db: Session = Depends(get_db)):
    email = _clean_email(payload.email)
    purpose = (payload.purpose or "email_verification").strip()
    if purpose not in ("email_verification", "password_reset"):
        purpose = "email_verification"

    if purpose == "password_reset":
        # Never leak existence
        user = require_user(db, email)
        if user is None:
            # Still rate-limit dummy to prevent probing
            issue_otp(db, email, purpose)  # may cooldown; ignore result
            return {"success": True, "message": GENERIC_OTP_MSG}
        return _issue_and_send(db, email, purpose, name=user.name, generic_message=True)

    # email_verification — only for existing (possibly unverified) users
    user = require_user(db, email)
    if user is None:
        return {"success": True, "message": GENERIC_OTP_MSG}
    if user.email_verified:
        return {"success": True, "message": "Email is already verified. Please login."}
    return _issue_and_send(db, email, purpose, name=user.name)


@router.post("/verify-email")
def verify_email(payload: VerifyEmailRequest, db: Session = Depends(get_db)):
    email = _clean_email(payload.email)
    ok, msg = consume_otp(db, email, "email_verification", payload.otp)
    if not ok:
        raise HTTPException(status_code=400, detail=msg)
    user = require_user(db, email)
    if user is None:
        raise HTTPException(status_code=404, detail="User not found.")
    user.email_verified = True
    db.commit()
    logger.info("Email verified for %s", email)
    return {"success": True, "message": "Email verified. You can now login."}


@router.post("/forgot-password")
def forgot_password(payload: ForgotPasswordRequest, db: Session = Depends(get_db)):
    email = _clean_email(payload.email)
    if not _valid_email(email):
        # Same generic response — do not validate differently for unknown emails
        return {"success": True, "message": GENERIC_OTP_MSG}
    return _issue_and_send(db, email, "password_reset", generic_message=True)


@router.post("/reset-password")
def reset_password(payload: ResetPasswordRequest, db: Session = Depends(get_db)):
    email = _clean_email(payload.email)
    if len(payload.new_password or "") < PASSWORD_MIN_LEN:
        raise HTTPException(
            status_code=400,
            detail=f"Password must be at least {PASSWORD_MIN_LEN} characters.",
        )
    ok, msg = consume_otp(db, email, "password_reset", payload.otp)
    if not ok:
        raise HTTPException(status_code=400, detail=msg)
    user = require_user(db, email)
    if user is None:
        raise HTTPException(status_code=400, detail="Invalid or expired OTP.")
    user.password_hash = hash_password(payload.new_password)
    user.email_verified = True  # password reset implies ownership
    db.commit()
    # Notify (best-effort — ignore failure)
    try:
        _, html = otp_email_template("password_changed", "", name=user.name)
        send_mail(to_email=email, subject="Your RackAI password was changed", html_body=html)
    except Exception as e:
        logger.warning("password_changed email skipped: %s", e)
    logger.info("Password reset for %s", email)
    return {"success": True, "message": "Password updated. Please login."}
