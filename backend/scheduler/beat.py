"""Планувальник фонових задач [Контейнер: Python, Celery beat].

- щогодини запускає звірку платежів з LiqPay (якщо callback не дійшов) — через Backend API [JSON/HTTPS];
- щохвилини перевіряє заявки, які 30 хв ніхто не прийняв, — передає їх оператору через Backend API;
- щодня робить резервну копію БД у сховище резервних копій і видаляє копії, старші за 30 днів (NFR 7.1–7.2).
"""
import datetime as dt
import logging
import os
import subprocess
import tempfile

import httpx
from celery import Celery
from celery.schedules import crontab

log = logging.getLogger("scheduler")
celery_app = Celery("scheduler", broker=os.environ.get("REDIS_URL", "redis://localhost:6379/0"))
celery_app.conf.task_default_queue = "scheduler"
API = os.environ.get("API_INTERNAL_URL", "http://api:8000")
HEADERS = {"X-Service-Token": os.environ.get("SERVICE_TOKEN", "scheduler-secret")}

celery_app.conf.beat_schedule = {
    "reconcile-payments-hourly": {"task": "scheduler.reconcile_payments", "schedule": crontab(minute=0)},
    "unassigned-requests": {"task": "scheduler.check_unassigned", "schedule": 60.0},
    "daily-backup": {"task": "scheduler.backup_database", "schedule": crontab(hour=3, minute=0)},
}


@celery_app.task(name="scheduler.reconcile_payments")
def reconcile_payments():
    r = httpx.post(f"{API}/api/payments/reconcile", headers=HEADERS, timeout=60)
    log.info("Звірка платежів: %s", r.text)


@celery_app.task(name="scheduler.check_unassigned")
def check_unassigned():
    r = httpx.post(f"{API}/api/masters/unassigned-check", headers=HEADERS, timeout=30)
    log.info("Заявки без майстра: %s", r.text)


@celery_app.task(name="scheduler.backup_database")
def backup_database():
    url = os.environ.get("DATABASE_URL", "")
    bucket = os.environ.get("BACKUP_BUCKET", "")
    if not url.startswith("postgres") or not bucket or not os.environ.get("S3_ENDPOINT_URL"):
        log.info("Бекап пропущено: не налаштовано PostgreSQL або сховище резервних копій")
        return
    import boto3
    s3 = boto3.client("s3", endpoint_url=os.environ["S3_ENDPOINT_URL"],
                      aws_access_key_id=os.environ.get("S3_ACCESS_KEY"),
                      aws_secret_access_key=os.environ.get("S3_SECRET_KEY"),
                      region_name=os.environ.get("S3_REGION", "auto"))
    try:
        s3.head_bucket(Bucket=bucket)
    except Exception:
        s3.create_bucket(Bucket=bucket)
    name = f"backups/backup-{dt.datetime.utcnow():%Y-%m-%d-%H%M}.sql.gz"  # окрема папка: кошик можна ділити з фото
    with tempfile.NamedTemporaryFile(suffix=".sql.gz") as f:
        subprocess.run(f"pg_dump '{url}' | gzip > {f.name}", shell=True, check=True)
        s3.upload_file(f.name, bucket, name)
    cutoff = dt.datetime.now(dt.timezone.utc) - dt.timedelta(days=30)
    for obj in s3.list_objects_v2(Bucket=bucket, Prefix="backups/").get("Contents", []):
        if obj["LastModified"] < cutoff:
            s3.delete_object(Bucket=bucket, Key=obj["Key"])
    log.info("Бекап збережено: %s", name)
