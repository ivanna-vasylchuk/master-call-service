"""Налаштування з змінних середовища. Секрети ніколи не пишемо в код (АЗВ-6)."""
from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    database_url: str = "sqlite:///./local.db"
    redis_url: str = ""  # порожньо -> Публікатор пише сповіщення лише в лог (режим тестів)
    jwt_secret: str = "local-dev-secret-change-me-in-production-0123456789"
    jwt_ttl_minutes: int = 60 * 12
    service_token: str = "scheduler-secret"  # токен Планувальника фонових задач для виклику API

    public_api_url: str = "http://localhost:8000"  # для callback LiqPay
    mobile_app_url: str = "http://localhost:8080"  # куди LiqPay повертає клієнта після оплати
    cors_origins: str = "*"

    commission_percent: float = 10.0  # комісія сервісу (5.2)
    unassigned_minutes: int = 30  # заявка без майстра -> оператору (10.5)

    liqpay_public_key: str = ""
    liqpay_private_key: str = ""

    google_maps_api_key: str = ""

    s3_endpoint_url: str = ""  # MinIO / Railway Bucket; порожньо -> локальна папка
    s3_public_endpoint_url: str = ""  # адреса сховища, яку бачить браузер (для pre-signed URL)
    s3_access_key: str = ""
    s3_secret_key: str = ""
    s3_bucket: str = "master-service-files"
    s3_region: str = "auto"

    class Config:
        env_file = ".env"


settings = Settings()
