"""Автотести ключових сценаріїв MVP."""
from app.adapters import task_publisher
from app.adapters.liqpay_adapter import LiqPayAdapter


def _catalog(c):
    cat = c.get("/api/requests/catalog").json()
    plumbing = next(x for x in cat["categories"] if x["name"] == "Сантехніка")
    district = next(d for d in cat["cities"][0]["districts"] if d["name"] == "Оболонський")
    return plumbing, district


def _new_request(c, h):
    plumbing, district = _catalog(c)
    r = c.post("/api/requests", headers=h["client"], json={
        "category_id": plumbing["id"], "district_id": district["id"],
        "address": "вул. Хрещатик, 1", "description": "Протікає змішувач на кухні"})
    assert r.status_code == 200, r.text
    return r.json()


def test_staff_needs_2fa(client):
    r = client.post("/api/auth/login", json={"email": "admin@test.ua", "password": "admin123"})
    assert r.status_code == 401


def test_full_flow_request_choose_pay_review(client, h):
    task_publisher.published.clear()
    req = _new_request(client, h)
    assert req["status"] == "Нова" and req["min_price"] == 300 and req["max_price"] == 1500
    # 10.2: сповіщення отримали обидва верифіковані майстри району з навичкою
    assert {p["kind"] for p in task_publisher.published} == {"new_request"}
    assert len(task_publisher.published) == 2

    # 3.7: майстер бачить заявку; 3.3/3.4: відгукується
    new = client.get("/api/masters/requests/new", headers=h["m1"]).json()
    assert any(x["id"] == req["id"] for x in new)
    assert client.post(f"/api/masters/requests/{req['id']}/accept", headers=h["m1"], json={"eta_hours": 2}).status_code == 200
    assert client.post(f"/api/masters/requests/{req['id']}/accept", headers=h["m2"], json={"eta_hours": 3}).status_code == 200
    # неверифікований майстер не може прийняти
    assert client.post(f"/api/masters/requests/{req['id']}/accept", headers=h["m3"], json={"eta_hours": 1}).status_code == 403

    # 3.8: до вибору майстер не бачить телефону клієнта
    r = client.get(f"/api/requests/{req['id']}", headers=h["m1"]).json()
    assert "phone" not in r["client"]

    cands = client.get(f"/api/masters/requests/{req['id']}/candidates", headers=h["client"]).json()
    assert len(cands) == 2
    m1_id = next(c["master"]["id"] for c in cands if c["master"]["name"].startswith("Олег"))
    r = client.post(f"/api/masters/requests/{req['id']}/choose/{m1_id}", headers=h["client"])
    assert r.status_code == 200 and r.json()["status"] == "Майстра обрано"
    r = client.get(f"/api/requests/{req['id']}", headers=h["m1"]).json()
    assert r["client"]["phone"] == "+380676767676"
    kinds = [p["kind"] for p in task_publisher.published]
    assert "chosen" in kinds and "not_chosen" in kinds

    # 3.5: чат
    assert client.post(f"/api/requests/{req['id']}/messages", headers=h["client"], json={"text": "Коли прийдете?"}).status_code == 200
    assert client.post(f"/api/requests/{req['id']}/messages", headers=h["m2"], json={"text": "Я"}).status_code == 403
    assert len(client.get(f"/api/requests/{req['id']}/messages", headers=h["m1"]).json()) == 1

    # 2.8: ціна поза діапазоном відхиляється
    assert client.post(f"/api/requests/{req['id']}/complete", headers=h["m1"], json={"final_price": 5000}).status_code == 400
    assert client.post(f"/api/requests/{req['id']}/complete", headers=h["m1"], json={"final_price": 1000}).status_code == 200

    # 5.5, 5.2: промокод і комісія
    q = client.get(f"/api/payments/requests/{req['id']}/quote?promo_code=MASTER10", headers=h["client"]).json()
    assert q["amount"] == 900 and q["commission"] == 100

    # 5.1: оплата; callback (демо-режим LiqPay, той самий підпис)
    co = client.post(f"/api/payments/requests/{req['id']}/checkout", headers=h["client"],
                     json={"promo_code": "MASTER10"}).json()
    assert co["demo"] is True
    a = LiqPayAdapter()
    info = a.decode(co["data"])
    # підроблений підпис відхиляється
    bad = client.post("/api/payments/liqpay/callback", data={"data": co["data"], "signature": "bad"})
    assert bad.status_code == 400
    data, sig = a.encode({**info, "status": "sandbox", "payment_id": 1})
    assert client.post("/api/payments/liqpay/callback", data={"data": data, "signature": sig}).status_code == 200
    r = client.get(f"/api/requests/{req['id']}", headers=h["client"]).json()
    assert r["status"] == "Оплачено"
    # повторна оплата блокується
    assert client.post(f"/api/payments/requests/{req['id']}/checkout", headers=h["client"], json={}).status_code == 400
    # 5.6: квитанція
    rec = client.get(f"/api/payments/{co['payment_id']}/receipt", headers=h["client"]).json()
    assert rec["amount"] == 900 and rec["promo_code"] == "MASTER10"

    # 6.1–6.3: відгук і рейтинг
    assert client.post(f"/api/reviews/requests/{req['id']}", headers=h["client"], json={"score": 5, "text": "Супер"}).status_code == 200
    assert client.post(f"/api/reviews/requests/{req['id']}", headers=h["client"], json={"score": 4}).status_code == 400
    mr = client.get(f"/api/reviews/masters/{m1_id}", headers=h["client"]).json()
    assert mr["master"]["rating"] == 5.0 and mr["master"]["rating_count"] == 1

    # 7.3: гарантійне звернення читає початкову заявку
    t = client.post("/api/support/tickets", headers=h["client"],
                    json={"kind": "Гарантія", "text": "Знову протікає", "request_id": req["id"]}).json()
    assert "повторно" in t["warranty_decision"]
    assert client.post(f"/api/support/tickets/{t['id']}/reply", headers=h["op"], json={"reply": "Майстер прийде завтра"}).status_code == 200

    # 5.3: виплата, 5.4: повернення
    assert client.post(f"/api/payments/{co['payment_id']}/payout", headers=h["admin"]).json()["payout_status"] == "Очікує переказу"
    assert client.post(f"/api/payments/{co['payment_id']}/refund", headers=h["op"], json={}).json()["status"] == "Повернено"

    # журнал аудиту
    audit = client.get("/api/admin/audit", headers=h["admin"]).json()
    actions = {a["action"] for a in audit}
    assert {"request_created", "master_chosen", "request_done", "payment_paid", "payment_refunded"} <= actions


def test_roles_are_checked(client, h):
    assert client.get("/api/admin/audit", headers=h["client"]).status_code == 403
    assert client.post("/api/requests", headers=h["m1"], json={"category_id": 1, "address": "a", "description": "b"}).status_code == 403
    assert client.post("/api/payments/reconcile").status_code == 403


def test_unassigned_escalation_and_manual_assign(client, h):
    from app.config import settings
    req = _new_request(client, h)
    settings.unassigned_minutes = 0
    r = client.post("/api/masters/unassigned-check", headers={"X-Service-Token": "svc"})
    assert r.json()["escalated"] >= 1
    open_ = client.get("/api/masters/requests/open", headers=h["op"]).json()
    assert any(x["id"] == req["id"] and x["escalated_to_operator"] for x in open_)
    masters = client.get("/api/admin/users?role=master", headers=h["op"]).json()
    m2 = next(m for m in masters if m["email"] == "master2@test.ua")
    r = client.post(f"/api/masters/requests/{req['id']}/assign/{m2['id']}", headers=h["op"])
    assert r.status_code == 200 and r.json()["assigned_by_operator"] is True
    settings.unassigned_minutes = 30


def test_verification_and_blocking(client, h):
    apps = client.get("/api/masters/applications?status=На розгляді", headers=h["admin"]).json()
    app_id = next(a["id"] for a in apps if a["master"]["name"] == "Андрій Ткаченко")
    assert client.post(f"/api/masters/applications/{app_id}/decision", headers=h["admin"],
                       json={"approve": True}).json()["status"] == "Схвалено"
    assert client.get("/api/auth/me", headers=h["m3"]).json()["verified"] is True
    users = client.get("/api/admin/users?role=master", headers=h["admin"]).json()
    m3 = next(m for m in users if m["email"] == "master3@test.ua")
    client.post(f"/api/admin/users/{m3['id']}/block", headers=h["admin"])
    assert client.get("/api/auth/me", headers=h["m3"]).status_code == 403
    client.post(f"/api/admin/users/{m3['id']}/unblock", headers=h["admin"])


def test_admin_catalog_new_city_without_code(client, h):
    city = client.post("/api/admin/cities", headers=h["admin"], json={"name": "Львів"}).json()
    client.post(f"/api/admin/cities/{city['id']}/districts", headers=h["admin"], json={"name": "Франківський"})
    cat = client.get("/api/requests/catalog").json()
    assert any(c["name"] == "Львів" and c["districts"] for c in cat["cities"])
    p = client.post("/api/admin/promo-codes", headers=h["admin"], json={"code": "winter", "percent": 15}).json()
    assert p["code"] == "WINTER"


def test_use_case_business_rules(client, h):
    """Правила з use-case’ів ПР 2: скасування до «Підтверджена», 7а/7б, без повторного платежу."""
    # прийняти скасовану заявку не можна (розширення 7а прийняття)
    req = _new_request(client, h)
    assert client.post(f"/api/requests/{req['id']}/cancel", headers=h["client"]).status_code == 200
    r = client.post(f"/api/masters/requests/{req['id']}/accept", headers=h["m1"], json={"eta_hours": 1})
    assert r.status_code == 400 and r.json()["detail"] == "Заявку скасовано клієнтом"

    # після вибору майстра («Підтверджена») скасувати вже не можна
    req = _new_request(client, h)
    client.post(f"/api/masters/requests/{req['id']}/accept", headers=h["m1"], json={"eta_hours": 1})
    m1 = client.get("/api/auth/me", headers=h["m1"]).json()["id"]
    assert client.post(f"/api/masters/requests/{req['id']}/choose/{m1}", headers=h["client"]).status_code == 200
    assert client.post(f"/api/requests/{req['id']}/cancel", headers=h["client"]).status_code == 400
    # 7б: інший майстер не може прийняти підтверджену заявку
    r = client.post(f"/api/masters/requests/{req['id']}/accept", headers=h["m2"], json={"eta_hours": 1})
    assert r.json()["detail"] == "Заявка вже неактивна"

    # поки платіж очікує підтвердження, новий не створюється (спецвимога 6 оплати)
    client.post(f"/api/requests/{req['id']}/complete", headers=h["m1"], json={"final_price": 500})
    a = client.post(f"/api/payments/requests/{req['id']}/checkout", headers=h["client"], json={}).json()
    b = client.post(f"/api/payments/requests/{req['id']}/checkout", headers=h["client"], json={}).json()
    assert a["payment_id"] == b["payment_id"]
    assert len(client.get(f"/api/payments/requests/{req['id']}", headers=h["client"]).json()) == 1
    # з іншою сумою (промокод) — відмова, доки перша спроба не завершилася
    r = client.post(f"/api/payments/requests/{req['id']}/checkout", headers=h["client"], json={"promo_code": "MASTER10"})
    assert r.status_code == 400

    # 7а створення: у районі немає майстрів — заявка одразу в операторів
    cat = client.get("/api/requests/catalog").json()
    cleaning = next(x for x in cat["categories"] if x["name"] == "Клінінгові послуги")
    district = next(d for d in cat["cities"][0]["districts"] if d["name"] == "Дарницький")
    r = client.post("/api/requests", headers=h["client"], json={
        "category_id": cleaning["id"], "district_id": district["id"], "address": "вул. Бориспільська, 9",
        "description": "Генеральне прибирання"}).json()
    opened = client.get("/api/masters/requests/open", headers=h["op"]).json()
    assert next(x for x in opened if x["id"] == r["id"])["escalated_to_operator"] is True


def test_reset_demo_data(client, h):
    """Адміністратор повертає демо-дані до початкового стану (останній тест: стирає заявки)."""
    assert client.post("/api/admin/reset-demo", headers=h["op"]).status_code == 403
    r = client.post("/api/admin/reset-demo", headers=h["admin"])
    assert r.status_code == 200, r.text
    assert r.json()["requests"] > 0
    from tests.conftest import login
    c = login(client, "client@test.ua", "client123")
    assert client.get("/api/requests", headers=c).json() == []
    m1 = login(client, "master1@test.ua", "master123")
    me = client.get("/api/auth/me", headers=m1).json()
    assert me["name"] == "Олег Литвиненко" and {s["name"] for s in me["skills"]} == {"Сантехніка", "Ремонт техніки"}
    assert len(client.get("/api/masters/applications", headers=h["admin"]).json()) == 1
    assert client.get("/api/payments", headers=h["admin"]).json() == []
    assert any(a["action"] == "demo_reset" for a in client.get("/api/admin/audit", headers=h["admin"]).json())
