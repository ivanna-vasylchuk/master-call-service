"""Сервіс підтримки [Python-клас]: звернення користувачів, скарги та гарантійні випадки.

Під час розгляду гарантійного звернення отримує дані початкової заявки з Репозиторію заявок,
щоб визначити, чи потрібно виконати роботу повторно."""
from datetime import timedelta

from sqlalchemy.orm import Session

from app.models import RequestStatus, Role, SupportTicket, User, now
from app.repositories.request_repository import RequestRepository
from app.repositories.review_support_repository import ReviewSupportRepository
from app.services.errors import require

KINDS = ("Питання", "Скарга", "Гарантія")
WARRANTY_DAYS = 30


class SupportService:
    def __init__(self, db: Session):
        self.db = db
        self.tickets = ReviewSupportRepository(db)
        self.requests = RequestRepository(db)

    # 7.1
    def create(self, user: User, kind: str, text: str, request_id: int | None) -> SupportTicket:
        require(kind in KINDS, f"Тип звернення: {', '.join(KINDS)}")
        require(text.strip(), "Опишіть звернення")
        if request_id:
            req = self.requests.get(request_id)
            require(req is not None and user.id in (req.client_id, req.chosen_master_id), "Заявку не знайдено", 404)
        require(kind != "Гарантія" or request_id, "Для гарантії вкажіть заявку")
        t = self.tickets.add_ticket(SupportTicket(user_id=user.id, kind=kind, text=text.strip(),
                                                  request_id=request_id))
        if kind == "Гарантія":
            t.warranty_decision = self._warranty_check(request_id)
        self.db.commit()
        return t

    def _warranty_check(self, request_id: int) -> str:
        req = self.requests.get(request_id)
        if req.status != RequestStatus.PAID:
            return "Гарантія діє лише для виконаних і оплачених заявок"
        if now() - req.updated_at > timedelta(days=WARRANTY_DAYS):
            return f"Гарантійний строк ({WARRANTY_DAYS} днів) минув"
        return f"Гарантійний випадок: майстер {req.chosen_master.name if req.chosen_master else ''} " \
               f"має повторно виконати роботу за заявкою №{req.id} безкоштовно"

    def list_for(self, user: User) -> list[SupportTicket]:
        return self.tickets.tickets(None if user.role in Role.STAFF else user.id)

    # 7.2, 7.3 — обробка оператором
    def reply(self, operator: User, ticket_id: int, reply: str, close: bool) -> SupportTicket:
        t = self.tickets.ticket(ticket_id)
        require(t is not None, "Звернення не знайдено", 404)
        require(reply.strip(), "Напишіть відповідь")
        t.reply = reply.strip()
        t.status = "Закрите" if close else "В роботі"
        self.db.commit()
        return t
