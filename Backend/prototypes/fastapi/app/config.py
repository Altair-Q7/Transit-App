from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict

ROOT = Path(__file__).resolve().parents[1]

class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=ROOT / '.env', extra='ignore')
    database_url: str
    jwt_secret: str
    environment: str = 'development'
    public_base_url: str = 'http://127.0.0.1:8000'
    cors_origins: str = 'http://127.0.0.1:5173,http://localhost:5173'
    demo_enabled: bool = True
    geoapify_api_key: str = ''
    map_provider: str = 'openfreemap'
    location_update_seconds: int = 10
    location_stale_seconds: int = 30
    location_max_accuracy: float = 100
    location_max_speed: float = 55
    location_retention_days: int = 90
    smtp_host: str = ''
    smtp_port: int = 587
    smtp_user: str = ''
    smtp_password: str = ''
    smtp_from: str = 'noreply@sarathy.example'
    access_seconds: int = 900
    refresh_days: int = 14

settings = Settings()
if len(settings.jwt_secret) < 32:
    raise RuntimeError('JWT_SECRET must contain at least 32 characters')
