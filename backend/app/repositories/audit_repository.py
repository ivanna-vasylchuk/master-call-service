"""Репозиторій журналу аудиту [SQLAlchemy]: лише додавання записів і читання."""
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import AuditRecord


class AuditRepository:
    def __init__(self, db: Session):
        self.db = db

    def append(self, record: AuditRecord) -> None:
        self.db.add(record)

    def latest(self, limit: int = 200) -> list[AuditRecord]:
        return list(self.db.scalars(select(AuditRecord).order_by(AuditRecord.id.desc()).limit(limit)))
