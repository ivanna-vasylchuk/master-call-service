"""Журнал аудиту [Python-клас]: фіксує дії із заявками й платежами (NFR 7.3).

Пишуть сервіси заявок, підбору майстрів і платежів; записи лише додаються.
"""
import json

from sqlalchemy.orm import Session

from app.models import AuditRecord
from app.repositories.audit_repository import AuditRepository


class AuditLog:
    def __init__(self, db: Session):
        self.repo = AuditRepository(db)

    def record(self, actor_id: int | None, action: str, entity: str, entity_id: int | None, **details) -> None:
        self.repo.append(AuditRecord(actor_id=actor_id, action=action, entity=entity, entity_id=entity_id,
                                     details=json.dumps(details, ensure_ascii=False, default=str)))

    def latest(self, limit: int = 200) -> list[AuditRecord]:
        return self.repo.latest(limit)
