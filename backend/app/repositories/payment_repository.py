"""Репозиторій платежів [SQLAlchemy]: платежі, повернення, виплати."""
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Payment, PaymentStatus


class PaymentRepository:
    def __init__(self, db: Session):
        self.db = db

    def add(self, p: Payment) -> Payment:
        self.db.add(p)
        self.db.flush()
        return p

    def get(self, payment_id: int) -> Payment | None:
        return self.db.get(Payment, payment_id)

    def by_order(self, order_id: str, for_update: bool = False) -> Payment | None:
        q = select(Payment).where(Payment.order_id == order_id)
        if for_update:
            q = q.with_for_update()
        return self.db.scalar(q)

    def for_request(self, request_id: int) -> list[Payment]:
        return list(self.db.scalars(select(Payment).where(Payment.request_id == request_id).order_by(Payment.id)))

    def pending(self) -> list[Payment]:
        return list(self.db.scalars(select(Payment).where(Payment.status == PaymentStatus.PENDING)))

    def all(self) -> list[Payment]:
        return list(self.db.scalars(select(Payment).order_by(Payment.id.desc())))

    def delete_all(self) -> int:
        """Демо-скидання: усі платежі."""
        from sqlalchemy import delete
        return self.db.execute(delete(Payment)).rowcount
