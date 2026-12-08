"""Публікатор завдань [Celery client]: ставить у чергу Redis завдання для Сервісу сповіщень.

API не чекає на FCM: лише кладе завдання в чергу (АЗВ-1, АЗВ-3).
"""
import logging

from app.config import settings

log = logging.getLogger("task_publisher")
_celery = None
published: list[dict] = []  # використовується в тестах, коли Redis не налаштовано


def _client():
    global _celery
    if _celery is None and settings.redis_url:
        from celery import Celery
        _celery = Celery("publisher", broker=settings.redis_url)
    return _celery


class TaskPublisher:
    def notify(self, user_id: int, kind: str, title: str, body: str) -> None:
        payload = {"user_id": user_id, "kind": kind, "title": title, "body": body}
        client = _client()
        if client is None:
            published.append(payload)
            log.info("[сповіщення без черги] %s", payload)
            return
        client.send_task("notifications.send", kwargs=payload, queue="notifications")
