"""Environment configuration shared by local Docker and Render deployments."""
from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

_INSECURE_DEFAULT_SECRET = "dev-secret-change-me"


class Settings(BaseSettings):
    app_name: str = "Sarathy"
    env: str = "development"  # development | demo | staging | production
    secret_key: str = _INSECURE_DEFAULT_SECRET
    algorithm: str = "HS256"
    access_token_expire_minutes: int = 1440

    database_url: str = "sqlite:///./sarathy.db"
    redis_url: str = "redis://localhost:6379/0"
    storage_backend: str = "memory"
    geoapify_api_key: str = ""
    cors_origins: str = "http://localhost:8787,http://127.0.0.1:8787"

    eta_gps_stale_seconds: int = 30
    eta_confidence_speed_variance: float = 0.35
    auto_create_tables: bool = True
    login_max_attempts: int = 5
    login_lockout_seconds: int = 300
    rate_limit_default: str = "240/minute"
    rate_limit_auth: str = "10/minute"
    operator_signup_code: str = ""

    # Demo accounts are explicitly enabled, never implicitly created in production.
    enable_demo_accounts: bool = False
    demo_account_password: str = ""

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @field_validator("database_url", mode="before")
    @classmethod
    def render_postgres_driver(cls, value):
        """Render provides postgres://; SQLAlchemy needs an explicit psycopg driver."""
        if isinstance(value, str):
            for prefix in ("postgres://", "postgresql://"):
                if value.startswith(prefix):
                    return "postgresql+psycopg://" + value[len(prefix):]
        return value

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

    @property
    def is_production(self) -> bool:
        return self.env.lower() in ("demo", "staging", "production")

    @property
    def demo_mode(self) -> bool:
        return self.enable_demo_accounts and self.env.lower() in ("development", "demo")

    def model_post_init(self, __context) -> None:
        if self.env not in ("development", "demo", "staging", "production"):
            raise ValueError("ENV must be development, demo, staging or production")
        if self.storage_backend not in ("memory", "redis"):
            raise ValueError("STORAGE_BACKEND must be memory or redis")
        if self.is_production and self.storage_backend == "memory":
            raise RuntimeError("STORAGE_BACKEND=memory is only for local development")
        if self.is_production and (self.secret_key == _INSECURE_DEFAULT_SECRET or len(self.secret_key) < 32):
            raise RuntimeError("SECRET_KEY must be a configured random value of at least 32 characters")
        if self.is_production and self.auto_create_tables:
            raise RuntimeError("AUTO_CREATE_TABLES must be false in hosted environments; run Alembic migrations")
        if self.is_production and self.database_url.startswith("sqlite"):
            raise RuntimeError("Hosted environments require persistent PostgreSQL or MariaDB, not SQLite")
        if self.enable_demo_accounts and self.env not in ("development", "demo"):
            raise RuntimeError("ENABLE_DEMO_ACCOUNTS is restricted to development or an explicitly named demo environment")
        if self.enable_demo_accounts and len(self.demo_account_password) < 12:
            raise RuntimeError("DEMO_ACCOUNT_PASSWORD must contain at least 12 characters when demo accounts are enabled")


settings = Settings()
