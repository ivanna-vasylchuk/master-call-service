"""Адаптер LiqPay [HTTP-клієнт, LiqPay API]: data + signature, перевірка підпису callback,
запит статусу платежу, повернення.

Без ключів працює в демо-режимі: замість сторінки LiqPay відкривається тестова сторінка API,
яка надсилає callback з таким самим підписом. Решта коду однакова в обох режимах.
"""
import base64
import hashlib
import json

import httpx

from app.config import settings

CHECKOUT_URL = "https://www.liqpay.ua/api/3/checkout"
REQUEST_URL = "https://www.liqpay.ua/api/request"
DEMO_PUBLIC, DEMO_PRIVATE = "demo_public", "demo_private"


class LiqPayAdapter:
    @property
    def demo(self) -> bool:
        return not (settings.liqpay_public_key and settings.liqpay_private_key)

    @property
    def _public(self) -> str:
        return DEMO_PUBLIC if self.demo else settings.liqpay_public_key

    @property
    def _private(self) -> str:
        return DEMO_PRIVATE if self.demo else settings.liqpay_private_key

    def encode(self, params: dict) -> tuple[str, str]:
        data = base64.b64encode(json.dumps(params, ensure_ascii=False).encode()).decode()
        return data, self.sign(data)

    def sign(self, data: str) -> str:
        raw = (self._private + data + self._private).encode()
        return base64.b64encode(hashlib.sha1(raw).digest()).decode()

    def verify(self, data: str, signature: str) -> bool:
        return self.sign(data) == signature

    @staticmethod
    def decode(data: str) -> dict:
        return json.loads(base64.b64decode(data).decode())

    def checkout(self, order_id: str, amount: float, description: str) -> dict:
        params = {
            "public_key": self._public, "version": 3, "action": "pay", "amount": round(amount, 2),
            "currency": "UAH", "description": description, "order_id": order_id, "sandbox": 1,
            "server_url": f"{settings.public_api_url}/api/payments/liqpay/callback",
            "result_url": settings.mobile_app_url,
        }
        data, signature = self.encode(params)
        if self.demo:
            url = f"{settings.public_api_url}/api/payments/demo-checkout?data={data}&signature={signature}"
        else:
            url = f"{CHECKOUT_URL}?data={data}&signature={signature}"
        return {"checkout_url": url, "data": data, "signature": signature, "demo": self.demo}

    def _request(self, params: dict) -> dict:
        if self.demo:
            return {"status": "demo"}
        data, signature = self.encode({"public_key": self._public, "version": 3, **params})
        try:
            r = httpx.post(REQUEST_URL, data={"data": data, "signature": signature}, timeout=10)
            return r.json()
        except Exception as e:
            return {"status": "error", "err_description": str(e)}

    def status(self, order_id: str) -> dict:
        return self._request({"action": "status", "order_id": order_id})

    def refund(self, order_id: str, amount: float) -> dict:
        if self.demo:
            return {"status": "reversed"}
        return self._request({"action": "refund", "order_id": order_id, "amount": round(amount, 2)})
