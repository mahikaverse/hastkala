import os
import sys
from pathlib import Path

# Ensure libpq is discoverable for psycopg's pure-Python implementation
# (binary wheels may be blocked by endpoint protection on some machines).
for _pg_root in (
    Path(r"C:\Program Files\PostgreSQL"),
    Path(r"C:\Program Files (x86)\PostgreSQL"),
):
    if _pg_root.exists():
        for _ver in sorted(_pg_root.iterdir(), reverse=True):
            _bin = _ver / "bin"
            if (_bin / "libpq.dll").exists() or (_bin / "psql.exe").exists():
                os.environ["PATH"] = f"{_bin}{os.pathsep}{os.environ.get('PATH', '')}"
                break

from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker

from app.core.config import settings

engine = create_engine(
    settings.DATABASE_URL,
    pool_pre_ping=True,
    future=True,
)
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False, future=True)


class Base(DeclarativeBase):
    pass


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def init_db() -> None:
    from app.models import Base as _  # noqa: F401
    from app.models import (  # noqa: F401
        Artisan,
        B2BEnquiry,
        B2BOrder,
        B2BQuote,
        B2BRequirement,
        B2BSavedArtisan,
        EmailOTP,
        Product,
        Store,
        User,
    )

    Base.metadata.create_all(engine)
