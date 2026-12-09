"""Репозиторій відгуків і звернень [SQLAlchemy]: відгуки, звернення, скарги."""
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import Review, SupportTicket


class ReviewSupportRepository:
    def __init__(self, db: Session):
        self.db = db

    def add_review(self, r: Review) -> Review:
        self.db.add(r)
        self.db.flush()
        return r

    def review_for_request(self, request_id: int) -> Review | None:
        return self.db.scalar(select(Review).where(Review.request_id == request_id))

    def reviews_for_master(self, master_id: int) -> list[Review]:
        return list(self.db.scalars(select(Review).where(Review.master_id == master_id).order_by(Review.id.desc())))

    def master_stats(self, master_id: int) -> tuple[float, int]:
        avg, cnt = self.db.execute(select(func.avg(Review.score), func.count(Review.id))
                                   .where(Review.master_id == master_id)).one()
        return float(avg or 0), int(cnt or 0)

    def add_ticket(self, t: SupportTicket) -> SupportTicket:
        self.db.add(t)
        self.db.flush()
        return t

    def ticket(self, ticket_id: int) -> SupportTicket | None:
        return self.db.get(SupportTicket, ticket_id)

    def tickets(self, user_id: int | None = None) -> list[SupportTicket]:
        q = select(SupportTicket).order_by(SupportTicket.id.desc())
        if user_id is not None:
            q = q.where(SupportTicket.user_id == user_id)
        return list(self.db.scalars(q))

    def delete_all(self) -> None:
        """Демо-скидання: відгуки й звернення."""
        from sqlalchemy import delete
        self.db.execute(delete(Review))
        self.db.execute(delete(SupportTicket))
