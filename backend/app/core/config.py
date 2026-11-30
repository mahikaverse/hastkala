from pathlib import Path

from pydantic_settings import BaseSettings

# Always read backend/.env (this file), no matter which folder you launch uvicorn from.
BACKEND_DIR = Path(__file__).resolve().parents[2]
ENV_FILE = BACKEND_DIR / ".env"


class Settings(BaseSettings):
    APP_NAME: str = "RackAI Backend"
    APP_VERSION: str = "0.1.0"
    DEBUG: bool = False

    # Always bind all interfaces so the server is reachable when deployed
    # (Render, Docker, LAN). Never use 127.0.0.1 in production.
    HOST: str = "0.0.0.0"
    # Render injects its own PORT env var — the value below is only a local default.
    PORT: int = 8000

    # Public origin of this API once deployed, e.g. https://hastkala-api.onrender.com
    # Used to turn relative upload paths into absolute URLs. Empty = relative paths.
    PUBLIC_BASE_URL: str = ""

    # Comma-separated list of allowed browser origins, or "*"
    CORS_ORIGINS: str = "*"

    # Preloading the rembg model downloads ~180MB at boot, which can blow the
    # deployment health-check window. Keep it off in the cloud; it loads lazily
    # on the first image request instead.
    PRELOAD_AI_MODEL: bool = False

    # PostgreSQL connection (SQLAlchemy + psycopg driver)
    DATABASE_URL: str = "postgresql+psycopg://postgres:postgres@localhost:5432/rackai"

    # JWT authentication
    JWT_SECRET_KEY: str = "change-me-in-production"
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    # Empty = local Ollama disabled (there is no Ollama on Render).
    # Set to http://localhost:11434 in local .env if you run Ollama locally.
    OLLAMA_BASE_URL: str = ""
    OLLAMA_MODEL: str = "qwen2.5:3b"
    OLLAMA_TIMEOUT: int = 120

    GROQ_API_KEY: str = ""
    GROQ_MODEL: str = "qwen/qwen3.8-27b"

    DEEPGRAM_API_KEY: str = ""

    # ── SMTP (OTP email) ──────────────────────────────────────────────
    SMTP_HOST: str = ""
    SMTP_PORT: int = 587
    SMTP_USERNAME: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_USE_TLS: bool = True
    SMTP_USE_SSL: bool = False
    SMTP_FROM_EMAIL: str = ""
    SMTP_FROM_NAME: str = "RackAI"

    # ── OTP auth ──────────────────────────────────────────────────────
    OTP_EXPIRY_MINUTES: int = 5
    OTP_LENGTH: int = 6
    OTP_RESEND_COOLDOWN_SECONDS: int = 60
    OTP_MAX_ATTEMPTS: int = 5

    model_config = {"env_file": str(ENV_FILE), "env_file_encoding": "utf-8"}

    @property
    def cors_origin_list(self) -> list[str]:
        raw = (self.CORS_ORIGINS or "*").strip()
        if raw == "*":
            return ["*"]
        return [o.strip() for o in raw.split(",") if o.strip()]

    @property
    def base_url(self) -> str:
        return (self.PUBLIC_BASE_URL or "").rstrip("/")


settings = Settings()
