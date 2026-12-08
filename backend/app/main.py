"""Backend API [Контейнер: Python, FastAPI] — уся бізнес-логіка, REST API для обох клієнтів, інтеграції.

Компоненти за шарами (рівень 3 моделі C4):
  routers/       — представлення (контролери)
  security/      — Модуль автентифікації та авторизації
  services/      — бізнес-логіка
  repositories/, adapters/ — дані та інтеграції
"""
import logging
import pathlib

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from sqlalchemy.exc import IntegrityError

from app.adapters.file_storage_adapter import FileStorageAdapter
from app.config import settings
from app.db import Base, SessionLocal, engine
from app.routers import (
    admin_router, auth_router, masters_router, payments_router, requests_router, reviews_router, support_router,
)
from app.services.errors import ServiceError

logging.basicConfig(level=logging.INFO)
app = FastAPI(title="Сервіс виклику побутових майстрів — Backend API", version="1.0")
app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origins.split(","), allow_methods=["*"],
                   allow_headers=["*"])


@app.exception_handler(ServiceError)
def service_error(_: Request, exc: ServiceError):
    return JSONResponse(status_code=exc.status, content={"detail": exc.message})


for r in (auth_router, requests_router, masters_router, payments_router, reviews_router, support_router,
          admin_router):
    app.include_router(r.router)


@app.on_event("startup")
def startup():
    Base.metadata.create_all(engine)
    for table in Base.metadata.sorted_tables:  # індекси, додані після першого запуску (create_all їх не додає)
        for index in table.indexes:
            try:
                index.create(engine, checkfirst=True)
            except Exception as e:  # інший екземпляр API вже створює цей індекс
                logging.info("Індекс %s: %s", index.name, e)
    from app.seed import seed
    try:
        with SessionLocal() as db:
            seed(db)
    except IntegrityError:  # кілька екземплярів API стартують одночасно — дані вже додав інший екземпляр
        logging.info("Демо-дані вже створено іншим екземпляром API")
    try:
        FileStorageAdapter().ensure_bucket()
    except Exception as e:  # сховище може ще запускатися
        logging.warning("Сховище недоступне: %s", e)


@app.get("/health")
def health():
    """Для моніторингу доступності (NFR 1.1, 6.1–6.3)."""
    with engine.connect() as c:
        c.exec_driver_sql("SELECT 1")
    return {"status": "ok"}


# --- локальне сховище лише для запуску без S3 (тести, розробка) ---
LOCAL_DIR = pathlib.Path("local_files")


@app.put("/api/files/local-upload/{key:path}")
async def local_upload(key: str, request: Request):
    if FileStorageAdapter().enabled or ".." in key:
        raise HTTPException(404)
    path = LOCAL_DIR / key
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(await request.body())
    return {"ok": True}


@app.get("/api/files/local/{key:path}")
def local_file(key: str):
    path = LOCAL_DIR / key
    if FileStorageAdapter().enabled or ".." in key or not path.exists():
        raise HTTPException(404)
    return FileResponse(path)
