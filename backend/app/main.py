"""Local photo storage + static serving for backend/uploads/."""

import logging

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.api.ai import get_remove_session, router as ai_router
from app.api.transcribe import router as transcribe_router
from app.api.extract import router as extract_router
from app.api.pricing import router as pricing_router
from app.api.voice_to_catalog import router as voice_to_catalog_router
from app.api.auth import router as auth_router
from app.api.products import router as products_router
from app.api.stream_stt import router as stream_stt_router
from app.api.b2b import router as b2b_router
from app.api.artisans import router as artisans_router
from app.api.marketing import router as marketing_router
from app.api.marketplace_prep import router as marketplace_prep_router
from app.core.config import settings
from app.core.database import SessionLocal, init_db
from app.core.storage import UPLOADS_DIR, ensure_upload_dirs

logger = logging.getLogger("rackai")
logging.basicConfig(level=logging.INFO)

app = FastAPI(
    title=settings.APP_NAME,
    version=settings.APP_VERSION,
)

# Local uploads: backend/uploads/{products,artisans,profiles,temp}
ensure_upload_dirs()
app.mount("/uploads", StaticFiles(directory=str(UPLOADS_DIR)), name="uploads")

origins = settings.cors_origin_list
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=origins != ["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(ai_router)
app.include_router(transcribe_router)
app.include_router(extract_router)
app.include_router(voice_to_catalog_router)
app.include_router(pricing_router)
app.include_router(auth_router)
app.include_router(products_router)
app.include_router(stream_stt_router)
app.include_router(b2b_router)
app.include_router(artisans_router)
app.include_router(marketing_router)
app.include_router(marketplace_prep_router)


@app.on_event("startup")
def startup_event():
    try:
        ensure_upload_dirs()
        logger.info("Upload directories ready under %s", UPLOADS_DIR)
    except Exception as e:
        logger.warning(f"Upload dir init failed: {e}")

    try:
        init_db()
        logger.info("Database tables ensured.")
    except Exception as e:
        logger.warning(f"Database init failed (is PostgreSQL running?): {e}")

    if not settings.PRELOAD_AI_MODEL:
        logger.info("AI model preload disabled (PRELOAD_AI_MODEL=false) — it will load on first use.")
        return
    try:
        logger.info("Loading AI model on startup...")
        get_remove_session()
        logger.info("AI model loaded. Server ready!")
    except Exception as e:
        logger.warning(f"Could not preload AI model on startup: {e}")


@app.get("/")
def root():
    return {"message": "RackAI Backend is running!", "status": "ok"}


@app.get("/health")
def health():
    return {"status": "healthy"}


@app.get("/health/db")
def health_db():
    try:
        db = SessionLocal()
        try:
            db.execute(__import__("sqlalchemy").text("SELECT 1"))
            return {"status": "connected", "database": True}
        finally:
            db.close()
    except Exception:
        return {"status": "unreachable", "database": False}


# Backward-compatible alias
@app.get("/health/supabase")
def health_supabase_alias():
    return health_db()
