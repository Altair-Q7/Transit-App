"""
Layer 3: The Data — MariaDB engine/session (historical source of truth).
Redis (high-frequency live ETA caching) lives separately in
app/services/redis_client.py since it's not a relational session.
"""
from sqlalchemy import create_engine, event
from sqlalchemy.orm import declarative_base, sessionmaker

from app.core.config import settings

engine = create_engine(
    settings.database_url,
    pool_pre_ping=True,
    pool_recycle=3600,
    **({"isolation_level": "READ COMMITTED"} if not settings.database_url.startswith("sqlite") else {}),
    connect_args=(
        {"check_same_thread": False} if settings.database_url.startswith("sqlite")
        else {"options": "-c timezone=UTC", "connect_timeout": 10} if settings.database_url.startswith("postgresql")
        else {}
    ),
)
if settings.database_url.startswith("sqlite"):
    @event.listens_for(engine, "connect")
    def enable_foreign_keys(connection, _):
        connection.execute("PRAGMA foreign_keys=ON")
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()


def get_db():
    """FastAPI dependency: yields a DB session per-request, always closed."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
