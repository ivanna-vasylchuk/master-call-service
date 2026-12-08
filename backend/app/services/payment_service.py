"""Сервіс платежів [Python-клас]: комісія, промокоди, квитанція, повернення, виплати, обробка результату
й звірка платежів. Зчитує статус заявки, збережений діапазон і остаточну ціну з Репозиторію заявок,
умови промокоду — з Репозиторію каталогу (АЗВ-5)."""
import uuid
from datetime import timedelta

from sqlalchemy.orm import Session

from app.adapters.liqpay_adapter import LiqPayAdapter
from app.adapters.task_publisher import TaskPublisher
from app.config import settings
from app.models import Payment, PaymentStatus, RequestStatus, Role, User, now
from app.repositories.catalog_repository import CatalogRepository
from app.repositories.payment_repository import PaymentRepository
from app.repositories.request_repository import RequestRepository
from app.services.audit_log import AuditLog
from app.services.errors import ServiceError, require

SUCCESS = {"success", "sandbox"}
PENDING_MINUTES = 30  # скільки чекаємо підтвердження, перш ніж дозволити нову спробу
FAILURE = {"failure", "error", "reversed"}


class PaymentService:
    def __init__(self, db: Session):
        self.db = db
        self.payments = PaymentRepository(db)
        self.requests = RequestRepository(db)
        self.catalog = CatalogRepository(db)
        self.liqpay = LiqPayAdapter()
        self.publisher = TaskPublisher()
        self.audit = AuditLog(db)

    def quote(self, request_id: int, promo_code: str | None) -> dict:
        """Розрахунок суми: остаточна ціна, знижка за промокодом (5.5), комісія сервісу (5.2)."""
        req = self.requests.get(request_id)
        require(req is not None, "Заявку не знайдено", 404)
        require(req.final_price is not None, "Майстер ще не вказав остаточну ціну")
        require(req.min_price <= req.final_price <= req.max_price, "Остаточна ціна поза діапазоном категорії")
        discount, code = 0.0, None
        if promo_code:
            promo = self.catalog.promo_by_code(promo_code.strip())
            require(promo is not None and promo.active and (promo.valid_until is None or promo.valid_until >= now()),
                    "Промокод недійсний")
            discount = round(req.final_price * promo.percent / 100, 2)
            code = promo.code
        commission = round(req.final_price * settings.commission_percent / 100, 2)
        return {"base_price": req.final_price, "discount": discount, "amount": round(req.final_price - discount, 2),
                "commission": commission, "promo_code": code}

    # 5.1 — онлайн-оплата
    def checkout(self, client: User, request_id: int, promo_code: str | None) -> dict:
        req = self.requests.get(request_id)
        require(req is not None, "Заявку не знайдено", 404)
        require(req.client_id == client.id, "Оплатити може лише автор заявки", 403)
        require(req.status == RequestStatus.DONE, "Оплата доступна після позначки «Виконано»")
        payments = self.payments.for_request(req.id)
        require(not any(p.status == PaymentStatus.PAID for p in payments),
                "Заявку вже оплачено")  # повторна оплата блокується
        q = self.quote(req.id, promo_code)
        pending = next((p for p in reversed(payments) if p.status == PaymentStatus.PENDING), None)
        if pending is not None:
            pending = self._sync(pending)  # можливо, LiqPay уже знає результат
            require(pending.status != PaymentStatus.PAID, "Заявку вже оплачено")
        if pending is not None and pending.status == PaymentStatus.PENDING:
            if now() - pending.created_at < timedelta(minutes=PENDING_MINUTES):
                # той самий платіж ще чекає підтвердження — новий не створюємо, повертаємо ту саму сторінку оплати
                require(abs(pending.amount - q["amount"]) < 0.01,
                        "Попередня оплата ще очікує підтвердження. Спробуйте через кілька хвилин")
                result = self.liqpay.checkout(pending.order_id, pending.amount, f"Оплата заявки №{req.id}")
                return {"payment_id": pending.id, **q, **result}
            pending.status = PaymentStatus.FAILED  # незавершена спроба оплати застаріла
            self.audit.record(client.id, "payment_expired", "payment", pending.id, request_id=req.id)
        payment = self.payments.add(Payment(
            request_id=req.id, order_id=f"req{req.id}-{uuid.uuid4().hex[:10]}", amount=q["amount"],
            base_price=q["base_price"], discount=q["discount"], commission=q["commission"],
            promo_code=q["promo_code"]))
        self.audit.record(client.id, "payment_created", "payment", payment.id, request_id=req.id, amount=q["amount"])
        self.db.commit()
        result = self.liqpay.checkout(payment.order_id, payment.amount, f"Оплата заявки №{req.id}")
        return {"payment_id": payment.id, **q, **result}

    # результат платежу від LiqPay (callback через Контролер платежів)
    def handle_callback(self, data: str, signature: str) -> Payment:
        if not self.liqpay.verify(data, signature):
            raise ServiceError("Невірний підпис LiqPay", 400)
        info = self.liqpay.decode(data)
        payment = self.payments.by_order(info.get("order_id", ""), for_update=True)
        require(payment is not None, "Платіж не знайдено", 404)
        if info.get("status") in SUCCESS:
            require(abs(float(info.get("amount", 0)) - payment.amount) < 0.01, "Сума не збігається з платежем")
        return self._apply(payment, info.get("status", ""), info.get("payment_id"))

    def _apply(self, payment: Payment, status: str, liqpay_id) -> Payment:
        """Платіж і статус заявки змінюються в ОДНІЙ транзакції БД (АЗВ-5)."""
        if payment.status != PaymentStatus.PENDING:
            return payment  # повторний callback не змінює вже оброблений платіж
        req = self.requests.get(payment.request_id)
        if status in SUCCESS:
            payment.status = PaymentStatus.PAID
            payment.paid_at = now()
            payment.liqpay_payment_id = str(liqpay_id) if liqpay_id else None
            payment.payout_status = "Очікує виплати"
            self.requests.set_status(req, RequestStatus.PAID)
            self.audit.record(None, "payment_paid", "payment", payment.id, request_id=req.id, amount=payment.amount)
            self.db.commit()  # одна транзакція: платіж + заявка + журнал
            self.publisher.notify(req.client_id, "paid", "Оплату отримано",
                                  f"Заявку №{req.id} оплачено: {payment.amount:.0f} грн. Квитанція в застосунку.")
            if req.chosen_master_id:
                self.publisher.notify(req.chosen_master_id, "paid", "Заявку оплачено",
                                      f"Клієнт оплатив заявку №{req.id}")
        elif status in FAILURE:
            payment.status = PaymentStatus.FAILED
            self.audit.record(None, "payment_failed", "payment", payment.id, status=status)
            self.db.commit()
        return payment

    def check_status(self, user: User, payment_id: int) -> Payment:
        payment = self.payments.get(payment_id)
        require(payment is not None, "Платіж не знайдено", 404)
        require(payment.request.client_id == user.id or user.role in Role.STAFF, "Немає доступу", 403)
        return self._sync(payment)

    def _sync(self, payment: Payment) -> Payment:
        if payment.status != PaymentStatus.PENDING or self.liqpay.demo:
            return payment
        res = self.liqpay.status(payment.order_id)
        if res.get("status") in SUCCESS | FAILURE:
            return self._apply(payment, res["status"], res.get("payment_id"))
        return payment

    # щогодинна звірка платежів «Очікується» (викликає Планувальник фонових задач)
    def reconcile(self) -> int:
        changed = 0
        for p in self.payments.pending():
            if self._sync(p).status != PaymentStatus.PENDING:
                changed += 1
        self.audit.record(None, "payments_reconciled", "payment", None, changed=changed)
        self.db.commit()
        return changed

    # 5.6 — квитанція
    def receipt(self, user: User, payment_id: int) -> dict:
        p = self.payments.get(payment_id)
        require(p is not None, "Платіж не знайдено", 404)
        req = p.request
        require(user.id in (req.client_id, req.chosen_master_id) or user.role in Role.STAFF, "Немає доступу", 403)
        require(p.status in (PaymentStatus.PAID, PaymentStatus.REFUNDED), "Квитанція доступна після оплати")
        return {"payment_id": p.id, "order_id": p.order_id, "request_id": req.id, "category": req.category.name,
                "master": req.chosen_master.name if req.chosen_master else "", "base_price": p.base_price,
                "discount": p.discount, "promo_code": p.promo_code, "amount": p.amount, "paid_at": p.paid_at,
                "status": p.status, "refunded_amount": p.refunded_amount}

    # 5.4 — повернення коштів (персонал)
    def refund(self, staff: User, payment_id: int, amount: float | None) -> Payment:
        p = self.payments.get(payment_id)
        require(p is not None, "Платіж не знайдено", 404)
        require(p.status == PaymentStatus.PAID, "Повернути можна лише оплачений платіж")
        amount = round(amount or p.amount, 2)
        require(0 < amount <= p.amount, "Невірна сума повернення")
        res = self.liqpay.refund(p.order_id, amount)
        require(res.get("status") in ("reversed", "success", "demo"),
                f"LiqPay відхилив повернення: {res.get('err_description', res.get('status'))}")
        p.refunded_amount = amount
        p.status = PaymentStatus.REFUNDED
        p.payout_status = "Скасовано"
        self.audit.record(staff.id, "payment_refunded", "payment", p.id, amount=amount)
        self.db.commit()
        self.publisher.notify(p.request.client_id, "refund", "Кошти повернено",
                              f"Повернення {amount:.0f} грн за заявку №{p.request_id}")
        return p

    # 5.3 — виплати майстрам
    def payout(self, admin: User, payment_id: int) -> Payment:
        """Тестовий режим LiqPay не виконує виплати на картку, тому виплата фіксується як
        «Очікує переказу» (відкрите питання: API виплат LiqPay чи ручний банківський переказ)."""
        p = self.payments.get(payment_id)
        require(p is not None, "Платіж не знайдено", 404)
        require(p.status == PaymentStatus.PAID, "Виплата можлива лише за оплачену заявку")
        require(p.payout_status == "Очікує виплати", "Виплату вже оформлено")
        p.payout_status = "Очікує переказу"
        self.audit.record(admin.id, "payout_created", "payment", p.id,
                          master_id=p.request.chosen_master_id, amount=round(p.base_price - p.commission, 2))
        self.db.commit()
        if p.request.chosen_master_id:
            self.publisher.notify(p.request.chosen_master_id, "payout", "Виплату оформлено",
                                  f"{p.base_price - p.commission:.0f} грн за заявку №{p.request_id}")
        return p

    def for_request(self, user: User, request_id: int) -> list[Payment]:
        req = self.requests.get(request_id)
        require(req is not None, "Заявку не знайдено", 404)
        require(user.id in (req.client_id, req.chosen_master_id) or user.role in Role.STAFF, "Немає доступу", 403)
        return self.payments.for_request(request_id)

    def all(self) -> list[Payment]:
        return self.payments.all()
