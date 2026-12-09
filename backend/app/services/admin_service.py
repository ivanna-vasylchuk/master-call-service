"""Сервіс адміністрування [Python-клас]: каталог і ціни, міста й райони, промокоди, блокування
(зберігає статус блокування через Репозиторій користувачів і майстрів)."""
from datetime import datetime

from sqlalchemy.orm import Session

from app.models import Category, City, District, PromoCode, Role, User
from app.repositories.catalog_repository import CatalogRepository
from app.repositories.payment_repository import PaymentRepository
from app.repositories.request_repository import RequestRepository
from app.repositories.review_support_repository import ReviewSupportRepository
from app.repositories.user_repository import UserRepository
from app.services.audit_log import AuditLog
from app.services.errors import require


class AdminService:
    def __init__(self, db: Session):
        self.db = db
        self.catalog = CatalogRepository(db)
        self.users = UserRepository(db)
        self.audit = AuditLog(db)

    # 8.1 — каталог послуг і цін, міста й райони (нове місто без зміни коду, АЗВ-8)
    def save_category(self, category_id: int | None, name: str, min_price: float, max_price: float,
                      active: bool) -> Category:
        require(0 < min_price <= max_price, "Мінімальна ціна має бути не більшою за максимальну")
        c = self.catalog.category(category_id) if category_id else self.catalog.add(Category(
            name=name, min_price=min_price, max_price=max_price))
        require(c is not None, "Категорію не знайдено", 404)
        c.name, c.min_price, c.max_price, c.active = name, min_price, max_price, active
        self.db.commit()
        return c

    def add_city(self, name: str) -> City:
        c = self.catalog.add(City(name=name.strip()))
        self.db.commit()
        return c

    def add_district(self, city_id: int, name: str) -> District:
        require(self.catalog.city(city_id) is not None, "Місто не знайдено", 404)
        d = self.catalog.add(District(city_id=city_id, name=name.strip()))
        self.db.commit()
        return d

    def all_categories(self):
        return self.catalog.categories(only_active=False)

    def cities(self):
        return self.catalog.cities()

    # 8.2 — акції та промокоди
    def save_promo(self, promo_id: int | None, code: str, percent: float, active: bool,
                   valid_until: datetime | None) -> PromoCode:
        require(0 < percent <= 50, "Знижка від 1 до 50 %")
        p = self.catalog.promo(promo_id) if promo_id else self.catalog.add(PromoCode(code=code.upper(), percent=percent))
        require(p is not None, "Промокод не знайдено", 404)
        p.code, p.percent, p.active, p.valid_until = code.upper(), percent, active, valid_until
        self.db.commit()
        return p

    def promos(self):
        return self.catalog.promos()

    # 8.3 — блокування користувачів
    def set_blocked(self, admin: User, user_id: int, blocked: bool) -> User:
        user = self.users.get(user_id)
        require(user is not None, "Користувача не знайдено", 404)
        require(user.role != Role.ADMIN, "Адміністратора заблокувати не можна")
        self.users.set_blocked(user, blocked)
        self.audit.record(admin.id, "user_blocked" if blocked else "user_unblocked", "user", user.id)
        self.db.commit()
        return user

    def users_list(self, role: str | None):
        return self.users.list_users(role)

    def audit_log(self):
        return self.audit.latest()

    def reset_demo(self, admin: User) -> dict:
        """Скидання тестових даних перед показом: заявки, платежі, відгуки, звернення, сповіщення,
        клієнти й майстри повертаються до початкового стану. Каталог, персонал і журнал аудиту лишаються."""
        from app.seed import create_demo_people, sync_demo

        reviews = ReviewSupportRepository(self.db)
        payments = PaymentRepository(self.db)
        requests = RequestRepository(self.db)
        reviews.delete_all()
        n_pay = payments.delete_all()
        n_req = requests.delete_all()
        n_users = self.users.delete_except_staff()
        create_demo_people(self.db)
        self.db.commit()
        sync_demo(self.db)
        self.audit.record(admin.id, "demo_reset", "system", None, requests=n_req, payments=n_pay, users=n_users)
        self.db.commit()
        return {"requests": n_req, "payments": n_pay, "users": n_users}
