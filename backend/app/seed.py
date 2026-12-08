"""Тестові дані для демонстрації (створюються, якщо база порожня)."""
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Category, City, District, MasterApplication, PromoCode, Role, User
from app.services.user_service import hash_password

DISTRICTS = ["Голосіївський", "Дарницький", "Деснянський", "Дніпровський", "Оболонський", "Печерський",
             "Подільський", "Святошинський", "Солом'янський", "Шевченківський"]
CATEGORIES = [("Сантехніка", 300, 1500), ("Електрика", 300, 1500), ("Дрібний ремонт меблів", 250, 1200),
              ("Встановлення побутової техніки", 400, 2000), ("Двері та замки", 300, 1300)]
OPERATOR_TOTP = "KZXW6YTBOJSWG33NNVQXEZLSMFZWK3TF"
ADMIN_TOTP = "MFSG22LJNZ2W4ZLSORUW63TFNBXW4ZLT"


def seed(db: Session) -> None:
    if db.scalar(select(User).limit(1)):
        return
    city = City(name="Київ")
    db.add(city)
    db.flush()
    d = {n: District(city_id=city.id, name=n) for n in DISTRICTS}
    db.add_all(d.values())
    cats = {n: Category(name=n, min_price=lo, max_price=hi) for n, lo, hi in CATEGORIES}
    db.add_all(cats.values())
    db.add(PromoCode(code="FIRST10", percent=10))
    pw = hash_password

    db.add(User(email="client@test.ua", password_hash=pw("client123"), role=Role.CLIENT, name="Олена Клієнтка",
                phone="+380501112233"))
    db.add(User(email="master1@test.ua", password_hash=pw("master123"), role=Role.MASTER, name="Андрій Сантехнік",
                phone="+380671234567", verified=True, rating=4.8, rating_count=0,
                skills=[cats["Сантехніка"], cats["Встановлення побутової техніки"]],
                districts=[d["Шевченківський"], d["Печерський"]]))
    db.add(User(email="master2@test.ua", password_hash=pw("master123"), role=Role.MASTER, name="Ігор Майстер",
                phone="+380931112244", verified=True, rating=4.5, rating_count=0,
                skills=[cats["Сантехніка"], cats["Електрика"]], districts=[d["Шевченківський"], d["Подільський"]]))
    m3 = User(email="master3@test.ua", password_hash=pw("master123"), role=Role.MASTER, name="Віктор Новачок",
              phone="+380661119900", verified=False,
              skills=[cats["Електрика"], cats["Двері та замки"]], districts=[d["Оболонський"]])
    db.add(m3)
    db.add(User(email="operator@test.ua", password_hash=pw("operator123"), role=Role.OPERATOR,
                name="Марія Оператор", phone="+380440000001", totp_secret=OPERATOR_TOTP))
    db.add(User(email="admin@test.ua", password_hash=pw("admin123"), role=Role.ADMIN, name="Адміністратор",
                phone="+380440000002", totp_secret=ADMIN_TOTP))
    db.flush()
    db.add(MasterApplication(user_id=m3.id, about="Електрик, 5 років досвіду", document_keys=""))
    db.commit()
