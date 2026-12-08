"""Сервіс сповіщень [Контейнер: Python, Celery worker].

Забирає завдання з Черги завдань (Redis) і надсилає push через Firebase Cloud Messaging.
Токени пристроїв читає з бази даних [SQL]. Якщо FCM не налаштовано, сповіщення лише
зберігається в таблиці, і застосунок показує його в розділі «Сповіщення».
"""
import json
import logging
import os

from celery import Celery
from sqlalchemy import create_engine, text

log = logging.getLogger("notification_service")
celery_app = Celery("notification_service", broker=os.environ.get("REDIS_URL", "redis://localhost:6379/0"))
celery_app.conf.task_default_queue = "notifications"

_db_url = os.environ.get("DATABASE_URL", "sqlite:///./local.db")
for old, new in (("postgres://", "postgresql+psycopg://"), ("postgresql://", "postgresql+psycopg://")):
    if _db_url.startswith(old):
        _db_url = _db_url.replace(old, new, 1)
engine = create_engine(_db_url, pool_pre_ping=True)


def _fcm_send(tokens: list[str], title: str, body: str) -> bool:
    creds_json = os.environ.get("FCM_CREDENTIALS_JSON", "")
    if not creds_json or not tokens:
        return False
    from google.auth.transport.requests import AuthorizedSession
    from google.oauth2 import service_account
    info = json.loads(creds_json)
    creds = service_account.Credentials.from_service_account_info(
        info, scopes=["https://www.googleapis.com/auth/firebase.messaging"])
    session = AuthorizedSession(creds)
    url = f"https://fcm.googleapis.com/v1/projects/{info['project_id']}/messages:send"
    ok = False
    for t in tokens:
        r = session.post(url, json={"message": {"token": t, "notification": {"title": title, "body": body}}})
        ok = ok or r.status_code == 200
        if r.status_code != 200:
            log.warning("FCM: %s %s", r.status_code, r.text[:200])
    return ok


@celery_app.task(name="notifications.send")
def send(user_id: int, kind: str, title: str, body: str) -> None:
    with engine.begin() as conn:
        tokens = [r[0] for r in conn.execute(text("SELECT token FROM device_tokens WHERE user_id = :u"),
                                             {"u": user_id})]
        try:
            pushed = _fcm_send(tokens, title, body)
        except Exception as e:  # FCM недоступний — сповіщення все одно збережеться
            log.warning("FCM помилка: %s", e)
            pushed = False
        conn.execute(text("INSERT INTO notifications (user_id, kind, title, body, delivered_push, created_at) "
                          "VALUES (:u, :k, :t, :b, :p, CURRENT_TIMESTAMP)"),
                     {"u": user_id, "k": kind, "t": title, "b": body, "p": pushed})
    log.info("Сповіщення користувачу %s: %s (push=%s)", user_id, title, pushed)
