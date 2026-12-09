"""Тестові дані для демонстрації. Каталог, промокод і демо-акаунти збігаються з прототипами ПР 3."""
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Category, City, District, MasterApplication, PromoCode, Role, User
from app.services.user_service import hash_password

DISTRICTS = ["Голосіївський", "Дарницький", "Деснянський", "Дніпровський", "Оболонський", "Печерський",
             "Подільський", "Святошинський", "Солом'янський", "Шевченківський"]
# 8 категорій прототипу ПР 3 (екран «Крок 1/4. Категорія»); діапазон — від найдешевшої до найдорожчої роботи категорії
CATEGORIES = [("Сантехніка", 300, 1500), ("Електрика", 150, 900), ("Ремонт техніки", 300, 1200),
              ("Дрібні роботи", 150, 800), ("Клінінгові послуги", 400, 3500), ("Оздоблювальні роботи", 350, 3000),
              ("Вікна та двері", 200, 900), ("Кондиціонери й опалення", 600, 4500)]
OLD_CATEGORIES = ["Дрібний ремонт меблів", "Встановлення побутової техніки", "Двері та замки"]
OLD_PRICES = {"Електрика": (300, 1500)}  # ціни першої версії, які замінюємо цінами прототипу
PROMO = ("MASTER10", 10)  # промокод з прототипу (головна клієнта, оплата)
OPERATOR_TOTP = "KZXW6YTBOJSWG33NNVQXEZLSMFZWK3TF"
ADMIN_TOTP = "MFSG22LJNZ2W4ZLSORUW63TFNBXW4ZLT"

# Демо-акаунти: імена й телефони з прототипу (клієнт Олексій Коваленко, майстри Олег, Ігор, Андрій)
# email: (старе ім'я з першої версії, нове ім'я, телефон, навички, райони)
DEMO_USERS = {
    "client@test.ua": ("Олена Клієнтка", "Олексій Коваленко", "+380676767676", None, None),
    "master1@test.ua": ("Андрій Сантехнік", "Олег Литвиненко", "+380671234567",
                        ["Сантехніка", "Ремонт техніки"], ["Оболонський", "Шевченківський"]),
    "master2@test.ua": ("Ігор Майстер", "Ігор Бондар", "+380931112244",
                        ["Сантехніка", "Електрика"], ["Оболонський", "Подільський"]),
    "master3@test.ua": ("Віктор Новачок", "Андрій Ткаченко", "+380661119900",
                        ["Електрика", "Вікна та двері"], ["Оболонський"]),
}


def seed(db: Session) -> None:
    if not db.scalar(select(User).limit(1)):
        _create(db)
    sync_demo(db)


def _create(db: Session) -> None:
    city = City(name="Київ")
    db.add(city)
    db.flush()
    db.add_all(District(city_id=city.id, name=n) for n in DISTRICTS)
    db.add_all(Category(name=n, min_price=lo, max_price=hi) for n, lo, hi in CATEGORIES)
    db.add(PromoCode(code=PROMO[0], percent=PROMO[1]))
    pw = hash_password
    db.add(User(email="operator@test.ua", password_hash=pw("operator123"), role=Role.OPERATOR,
                name="Марія Оператор", phone="+380440000001", totp_secret=OPERATOR_TOTP))
    db.add(User(email="admin@test.ua", password_hash=pw("admin123"), role=Role.ADMIN, name="Адміністратор",
                phone="+380440000002", totp_secret=ADMIN_TOTP))
    create_demo_people(db)


def create_demo_people(db: Session) -> None:
    """Демо-клієнт і майстри з прототипу; майстер 3 — з анкетою на розгляді."""
    pw = hash_password
    db.add(User(email="client@test.ua", password_hash=pw("client123"), role=Role.CLIENT, name="Олексій Коваленко",
                phone="+380676767676"))
    db.add(User(email="master1@test.ua", password_hash=pw("master123"), role=Role.MASTER, name="Олег Литвиненко",
                phone="+380671234567", verified=True, rating=4.8, rating_count=0))
    db.add(User(email="master2@test.ua", password_hash=pw("master123"), role=Role.MASTER, name="Ігор Бондар",
                phone="+380931112244", verified=True, rating=4.9, rating_count=0))
    m3 = User(email="master3@test.ua", password_hash=pw("master123"), role=Role.MASTER, name="Андрій Ткаченко",
              phone="+380661119900", verified=False)
    db.add(m3)
    db.flush()
    db.add(MasterApplication(user_id=m3.id, about="Електрик, 5 років досвіду. Вікна, двері, проводка.", document_keys=""))
    db.flush()


def sync_demo(db: Session) -> None:
    """Підтягує вже створену базу до даних прототипу: каталог, промокод, демо-акаунти.

    Безпечно запускати багато разів. Акаунти, які користувач уже перейменував сам, не чіпаємо.
    """
    cats = {c.name: c for c in db.scalars(select(Category))}
    for name, lo, hi in CATEGORIES:
        c = cats.get(name)
        if c is None:
            c = Category(name=name, min_price=lo, max_price=hi, active=True)
            db.add(c)
            cats[name] = c
        elif name in OLD_PRICES and (c.min_price, c.max_price) == OLD_PRICES[name]:
            c.min_price, c.max_price = lo, hi
    for name in OLD_CATEGORIES:
        if name in cats:
            cats[name].active = False
    if not db.scalar(select(PromoCode).where(PromoCode.code == PROMO[0])):
        db.add(PromoCode(code=PROMO[0], percent=PROMO[1]))
    db.flush()

    districts = {d.name: d for d in db.scalars(select(District))}
    for email, (old, new, phone, skills, dists) in DEMO_USERS.items():
        u = db.scalar(select(User).where(User.email == email))
        if u is None or u.name not in (old, new):
            continue  # акаунт перейменовано вручну — не чіпаємо
        renamed = u.name == old
        u.name = new
        if renamed:
            u.phone = phone
        if skills is not None and (renamed or not u.skills):
            u.skills = [cats[s] for s in skills]
            u.districts = [districts[d] for d in dists if d in districts]
    db.commit()
