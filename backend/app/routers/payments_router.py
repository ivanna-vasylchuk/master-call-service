"""Контролер платежів [FastAPI router]: оплата, промокод, квитанція, callback від LiqPay, звірка, виплати."""
import html

from fastapi import APIRouter, Depends, Form
from fastapi.responses import HTMLResponse
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Payment, Role, User
from app.routers.schemas import CheckoutIn, RefundIn
from app.security.auth_dependency import current_user, require_roles, require_service
from app.services.payment_service import PaymentService

router = APIRouter(prefix="/api/payments", tags=["Контролер платежів"])


def payment_out(p: Payment) -> dict:
    return {"id": p.id, "request_id": p.request_id, "order_id": p.order_id, "amount": p.amount,
            "base_price": p.base_price, "discount": p.discount, "commission": p.commission,
            "promo_code": p.promo_code, "status": p.status, "paid_at": p.paid_at,
            "refunded_amount": p.refunded_amount, "payout_status": p.payout_status, "created_at": p.created_at}


@router.get("/requests/{request_id}/quote")
def quote(request_id: int, promo_code: str | None = None, user: User = Depends(current_user),
          db: Session = Depends(get_db)):
    return PaymentService(db).quote(request_id, promo_code)


@router.post("/requests/{request_id}/checkout")
def checkout(request_id: int, body: CheckoutIn, user: User = Depends(require_roles(Role.CLIENT)),
             db: Session = Depends(get_db)):
    return PaymentService(db).checkout(user, request_id, body.promo_code)


@router.get("/requests/{request_id}")
def for_request(request_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return [payment_out(p) for p in PaymentService(db).for_request(user, request_id)]


@router.post("/liqpay/callback")
def liqpay_callback(data: str = Form(...), signature: str = Form(...), db: Session = Depends(get_db)):
    """Результат платежу від LiqPay [HTTPS, callback]. Підпис перевіряє Адаптер LiqPay."""
    p = PaymentService(db).handle_callback(data, signature)
    return {"ok": True, "status": p.status}


@router.get("/demo-checkout", response_class=HTMLResponse)
def demo_checkout(data: str, signature: str):
    """Тестова сторінка оплати, коли ключі LiqPay не задано. Надсилає той самий callback."""
    from app.adapters.liqpay_adapter import LiqPayAdapter
    a = LiqPayAdapter()
    info = a.decode(data)
    ok_data, ok_sig = a.encode({**info, "status": "sandbox", "payment_id": "demo"})
    return f"""<!doctype html><html lang="uk"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Тестова оплата</title><body style="font-family:sans-serif;max-width:420px;margin:40px auto;padding:0 16px">
<h2>Тестова оплата (демо-режим LiqPay)</h2><p>{html.escape(info.get('description',''))}</p>
<p style="font-size:28px"><b>{info.get('amount')} грн</b></p>
<form method="post" action="/api/payments/liqpay/callback" target="_self" id="f">
<input type="hidden" name="data" value="{ok_data}"><input type="hidden" name="signature" value="{ok_sig}">
<button style="font-size:18px;padding:12px 24px">Оплатити</button></form>
<p style="color:#666">Ключі LiqPay не налаштовано, тому це імітація сторінки LiqPay.
Після оплати поверніться в застосунок.</p>
<script>document.getElementById('f').addEventListener('submit',async e=>{{e.preventDefault();
await fetch(e.target.action,{{method:'POST',body:new FormData(e.target)}});
document.body.innerHTML='<h2>Оплачено ✓</h2><p><a href="{html.escape(info.get('result_url',''))}">Повернутися в застосунок</a></p>';}});</script>
</body></html>"""


@router.post("/{payment_id}/check-status")
def check_status(payment_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return payment_out(PaymentService(db).check_status(user, payment_id))


@router.get("/{payment_id}/receipt")
def receipt(payment_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return PaymentService(db).receipt(user, payment_id)


@router.post("/reconcile", dependencies=[Depends(require_service)])
def reconcile(db: Session = Depends(get_db)):
    """Викликає Планувальник фонових задач щогодини: звірка платежів зі статусом «Очікується»."""
    return {"changed": PaymentService(db).reconcile()}


@router.get("")
def all_payments(user: User = Depends(require_roles(*Role.STAFF)), db: Session = Depends(get_db)):
    return [payment_out(p) for p in PaymentService(db).all()]


@router.post("/{payment_id}/refund")
def refund(payment_id: int, body: RefundIn, user: User = Depends(require_roles(*Role.STAFF)),
           db: Session = Depends(get_db)):
    return payment_out(PaymentService(db).refund(user, payment_id, body.amount))


@router.post("/{payment_id}/payout")
def payout(payment_id: int, user: User = Depends(require_roles(Role.ADMIN)), db: Session = Depends(get_db)):
    return payment_out(PaymentService(db).payout(user, payment_id))
