"""Репозиторій заявок [SQLAlchemy]: заявки, кандидати, історія статусів, повідомлення чату,
збережений діапазон цін і остаточна ціна."""
from datetime import datetime

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Candidate, ChatMessage, RequestPhoto, ServiceRequest, StatusHistory


class RequestRepository:
    def __init__(self, db: Session):
        self.db = db

    def get(self, request_id: int) -> ServiceRequest | None:
        return self.db.get(ServiceRequest, request_id)

    def add(self, req: ServiceRequest) -> ServiceRequest:
        self.db.add(req)
        self.db.flush()
        self.add_history(req, req.status)
        return req

    def set_status(self, req: ServiceRequest, status: str) -> None:
        req.status = status
        self.add_history(req, status)

    def add_history(self, req: ServiceRequest, status: str) -> None:
        self.db.add(StatusHistory(request_id=req.id, status=status))

    def for_client(self, client_id: int) -> list[ServiceRequest]:
        return list(self.db.scalars(select(ServiceRequest).where(ServiceRequest.client_id == client_id)
                                    .order_by(ServiceRequest.id.desc())))

    def for_master(self, master_id: int) -> list[ServiceRequest]:
        return list(self.db.scalars(select(ServiceRequest).where(ServiceRequest.chosen_master_id == master_id)
                                    .order_by(ServiceRequest.id.desc())))

    def open_for(self, category_ids: list[int], district_ids: list[int]) -> list[ServiceRequest]:
        if not category_ids or not district_ids:
            return []
        return list(self.db.scalars(
            select(ServiceRequest).where(
                ServiceRequest.status.in_(["Нова", "Є кандидати"]),
                ServiceRequest.category_id.in_(category_ids),
                ServiceRequest.district_id.in_(district_ids),
            ).order_by(ServiceRequest.id.desc())))

    def unassigned_older_than(self, moment: datetime) -> list[ServiceRequest]:
        return list(self.db.scalars(select(ServiceRequest).where(
            ServiceRequest.status.in_(["Нова", "Є кандидати"]),
            ServiceRequest.created_at <= moment,
        ).order_by(ServiceRequest.id)))

    def escalated(self) -> list[ServiceRequest]:
        return list(self.db.scalars(select(ServiceRequest).where(
            ServiceRequest.escalated_to_operator.is_(True),
            ServiceRequest.status.in_(["Нова", "Є кандидати"])).order_by(ServiceRequest.id)))

    def all(self) -> list[ServiceRequest]:
        return list(self.db.scalars(select(ServiceRequest).order_by(ServiceRequest.id.desc())))

    # --- фото ---
    def add_photo(self, req: ServiceRequest, key: str) -> None:
        self.db.add(RequestPhoto(request_id=req.id, file_key=key))

    # --- кандидати ---
    def candidate(self, request_id: int, master_id: int) -> Candidate | None:
        return self.db.scalar(select(Candidate).where(Candidate.request_id == request_id,
                                                      Candidate.master_id == master_id))

    def add_candidate(self, cand: Candidate) -> Candidate:
        self.db.add(cand)
        self.db.flush()
        return cand

    def candidates(self, request_id: int) -> list[Candidate]:
        return list(self.db.scalars(select(Candidate).where(Candidate.request_id == request_id)
                                    .order_by(Candidate.id)))

    # --- чат ---
    def add_message(self, msg: ChatMessage) -> ChatMessage:
        self.db.add(msg)
        self.db.flush()
        return msg

    def messages(self, request_id: int) -> list[ChatMessage]:
        return list(self.db.scalars(select(ChatMessage).where(ChatMessage.request_id == request_id)
                                    .order_by(ChatMessage.id)))

    def delete_all(self) -> int:
        """Демо-скидання: заявки разом із фото, історією, кандидатами й чатом."""
        from sqlalchemy import delete
        from app.models import RequestPhoto, StatusHistory
        for model in (RequestPhoto, StatusHistory, Candidate, ChatMessage):
            self.db.execute(delete(model))
        n = self.db.execute(delete(ServiceRequest)).rowcount
        if self.db.get_bind().dialect.name == "postgresql":
            from sqlalchemy import text
            # перша нова заявка отримає №1024, як у прототипі ПР 3
            self.db.execute(text("ALTER SEQUENCE requests_id_seq RESTART WITH 1024"))
        return n
