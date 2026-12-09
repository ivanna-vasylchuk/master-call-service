"""Репозиторій користувачів і майстрів [SQLAlchemy]: профілі, ролі, навички, райони,
блокування, рейтинг, анкети майстрів, токени пристроїв."""
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import (
    DeviceToken, District, MasterApplication, Notification, Role, User, master_districts, master_skills,
)


class UserRepository:
    def __init__(self, db: Session):
        self.db = db

    def get(self, user_id: int) -> User | None:
        return self.db.get(User, user_id)

    def by_email(self, email: str) -> User | None:
        return self.db.scalar(select(User).where(User.email == email.lower()))

    def add(self, user: User) -> User:
        self.db.add(user)
        self.db.flush()
        return user

    def list_users(self, role: str | None = None) -> list[User]:
        q = select(User).order_by(User.id)
        if role:
            q = q.where(User.role == role)
        return list(self.db.scalars(q))

    def masters_for(self, category_id: int, district_id: int, verified_only: bool = True) -> list[User]:
        """Список майстрів району з потрібною навичкою (3.1, 3.7), за рейтингом."""
        q = (
            select(User)
            .join(master_skills, master_skills.c.user_id == User.id)
            .join(master_districts, master_districts.c.user_id == User.id)
            .where(User.role == Role.MASTER, User.blocked.is_(False),
                   master_skills.c.category_id == category_id,
                   master_districts.c.district_id == district_id)
            .order_by(User.rating.desc())
        )
        if verified_only:
            q = q.where(User.verified.is_(True))
        return list(self.db.scalars(q).unique())

    def set_blocked(self, user: User, blocked: bool) -> None:
        user.blocked = blocked

    def save_rating(self, master: User, rating: float, count: int) -> None:
        master.rating = rating
        master.rating_count = count

    # --- анкети майстрів ---
    def add_application(self, app: MasterApplication) -> MasterApplication:
        self.db.add(app)
        self.db.flush()
        return app

    def get_application(self, app_id: int) -> MasterApplication | None:
        return self.db.get(MasterApplication, app_id)

    def applications(self, status: str | None = None) -> list[MasterApplication]:
        q = select(MasterApplication).order_by(MasterApplication.id.desc())
        if status:
            q = q.where(MasterApplication.status == status)
        return list(self.db.scalars(q))

    def latest_application(self, user_id: int) -> MasterApplication | None:
        return self.db.scalar(select(MasterApplication).where(MasterApplication.user_id == user_id)
                              .order_by(MasterApplication.id.desc()))

    # --- пристрої й сповіщення ---
    def add_device_token(self, user_id: int, token: str) -> None:
        exists = self.db.scalar(select(DeviceToken).where(DeviceToken.user_id == user_id, DeviceToken.token == token))
        if not exists:
            self.db.add(DeviceToken(user_id=user_id, token=token))

    def notifications(self, user_id: int) -> list[Notification]:
        return list(self.db.scalars(select(Notification).where(Notification.user_id == user_id)
                                    .order_by(Notification.id.desc()).limit(50)))

    def districts_by_ids(self, ids: list[int]) -> list[District]:
        return list(self.db.scalars(select(District).where(District.id.in_(ids)))) if ids else []

    def delete_except_staff(self) -> int:
        """Демо-скидання: сповіщення всіх, а також клієнти й майстри з їхніми анкетами, навичками й районами."""
        from sqlalchemy import delete
        self.db.execute(delete(Notification))
        ids = [u.id for u in self.db.scalars(select(User).where(User.role.in_([Role.CLIENT, Role.MASTER])))]
        if not ids:
            return 0
        for stmt in (delete(MasterApplication).where(MasterApplication.user_id.in_(ids)),
                     delete(DeviceToken).where(DeviceToken.user_id.in_(ids)),
                     master_skills.delete().where(master_skills.c.user_id.in_(ids)),
                     master_districts.delete().where(master_districts.c.user_id.in_(ids))):
            self.db.execute(stmt)
        self.db.expunge_all()
        return self.db.execute(delete(User).where(User.id.in_(ids))).rowcount
