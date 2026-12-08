"""Сервіс користувачів [Python-клас]: реєстрація, профілі, паролі (bcrypt), TOTP-2FA для персоналу."""
import bcrypt
import pyotp
from sqlalchemy.orm import Session

from app.models import Role, User
from app.repositories.catalog_repository import CatalogRepository
from app.repositories.user_repository import UserRepository
from app.services.errors import ServiceError, require


def hash_password(p: str) -> str:
    return bcrypt.hashpw(p.encode(), bcrypt.gensalt()).decode()


def check_password(p: str, h: str) -> bool:
    try:
        return bcrypt.checkpw(p.encode(), h.encode())
    except ValueError:
        return False


class UserService:
    def __init__(self, db: Session):
        self.db = db
        self.users = UserRepository(db)

    def register(self, email: str, password: str, name: str, phone: str, role: str) -> User:
        require(role in (Role.CLIENT, Role.MASTER), "Реєстрація доступна клієнтам і майстрам")
        require(len(password) >= 6, "Пароль має містити щонайменше 6 символів")
        require(self.users.by_email(email) is None, "Користувач з таким email уже існує", 409)
        user = self.users.add(User(email=email.lower(), password_hash=hash_password(password), name=name,
                                   phone=phone, role=role))
        self.db.commit()
        return user

    def login(self, email: str, password: str, totp_code: str | None) -> User:
        user = self.users.by_email(email)
        if user is None or not check_password(password, user.password_hash):
            raise ServiceError("Невірний email або пароль", 401)
        require(not user.blocked, "Користувача заблоковано", 403)
        if user.role in Role.STAFF and user.totp_secret:
            require(totp_code, "Введіть код з застосунку автентифікації (2FA)", 401)
            require(pyotp.TOTP(user.totp_secret).verify(totp_code, valid_window=1), "Невірний код 2FA", 401)
        return user

    def update_profile(self, user: User, name: str | None, phone: str | None, password: str | None) -> User:
        if name:
            user.name = name
        if phone is not None:
            user.phone = phone
        if password:
            require(len(password) >= 6, "Пароль має містити щонайменше 6 символів")
            user.password_hash = hash_password(password)
        self.db.commit()
        return user

    def update_master_profile(self, user: User, category_ids: list[int], district_ids: list[int]) -> User:
        """Навички й райони майстра (1.4)."""
        require(user.role == Role.MASTER, "Лише для майстрів", 403)
        cat_repo = CatalogRepository(self.db)
        user.skills = [c for c in (cat_repo.category(i) for i in category_ids) if c]
        user.districts = self.users.districts_by_ids(district_ids)
        self.db.commit()
        return user

    def setup_2fa(self, user: User) -> dict:
        require(user.role in Role.STAFF, "2FA налаштовується для персоналу", 403)
        secret = pyotp.random_base32()
        user.totp_secret = secret
        self.db.commit()
        return {"secret": secret, "otpauth_url": pyotp.TOTP(secret).provisioning_uri(user.email, "Сервіс майстрів")}

    def add_device_token(self, user: User, token: str) -> None:
        self.users.add_device_token(user.id, token)
        self.db.commit()

    def notifications(self, user: User):
        return self.users.notifications(user.id)
