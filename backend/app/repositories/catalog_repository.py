"""Репозиторій каталогу [SQLAlchemy]: категорії, ціни, міста, райони, умови промокодів."""
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import Category, City, District, PromoCode


class CatalogRepository:
    def __init__(self, db: Session):
        self.db = db

    def categories(self, only_active: bool = True) -> list[Category]:
        q = select(Category).order_by(Category.id)  # порядок як у прототипі ПР 3
        if only_active:
            q = q.where(Category.active.is_(True))
        return list(self.db.scalars(q))

    def category(self, category_id: int) -> Category | None:
        return self.db.get(Category, category_id)

    def cities(self) -> list[City]:
        return list(self.db.scalars(select(City).order_by(City.name)))

    def district(self, district_id: int) -> District | None:
        return self.db.get(District, district_id)

    def district_by_name(self, name: str) -> District | None:
        return self.db.scalar(select(District).where(func.lower(District.name) == name.lower()))

    def add(self, obj):
        self.db.add(obj)
        self.db.flush()
        return obj

    def city(self, city_id: int) -> City | None:
        return self.db.get(City, city_id)

    def promo_by_code(self, code: str) -> PromoCode | None:
        return self.db.scalar(select(PromoCode).where(func.upper(PromoCode.code) == code.upper()))

    def promo(self, promo_id: int) -> PromoCode | None:
        return self.db.get(PromoCode, promo_id)

    def promos(self) -> list[PromoCode]:
        return list(self.db.scalars(select(PromoCode).order_by(PromoCode.id)))
