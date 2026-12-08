"""Таблиці бази даних (контейнер «База даних», PostgreSQL).

Одна БД для всіх репозиторіїв, як на діаграмі рівня 3.
"""
from datetime import datetime, timezone

from sqlalchemy import (
    Boolean, Column, DateTime, Float, ForeignKey, Integer, String, Table, Text, UniqueConstraint,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db import Base


def now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


class Role:
    CLIENT = "client"
    MASTER = "master"
    OPERATOR = "operator"
    ADMIN = "admin"
    STAFF = (OPERATOR, ADMIN)


class RequestStatus:
    NEW = "Нова"
    HAS_CANDIDATES = "Є кандидати"
    MASTER_CHOSEN = "Майстра обрано"
    DONE = "Виконано"
    PAID = "Оплачено"
    CANCELLED = "Скасовано"


class PaymentStatus:
    PENDING = "Очікується"
    PAID = "Оплачено"
    FAILED = "Помилка"
    REFUNDED = "Повернено"


master_skills = Table(
    "master_skills", Base.metadata,
    Column("user_id", ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
    Column("category_id", ForeignKey("categories.id", ondelete="CASCADE"), primary_key=True),
)
master_districts = Table(
    "master_districts", Base.metadata,
    Column("user_id", ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
    Column("district_id", ForeignKey("districts.id", ondelete="CASCADE"), primary_key=True),
)


# ---------- Каталог (Репозиторій каталогу) ----------
class City(Base):
    __tablename__ = "cities"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(100), unique=True)
    districts = relationship("District", back_populates="city", order_by="District.name")


class District(Base):
    __tablename__ = "districts"
    id: Mapped[int] = mapped_column(primary_key=True)
    city_id: Mapped[int] = mapped_column(ForeignKey("cities.id"))
    name: Mapped[str] = mapped_column(String(100))
    city = relationship("City", back_populates="districts")


class Category(Base):
    __tablename__ = "categories"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(100), unique=True)
    min_price: Mapped[float] = mapped_column(Float)
    max_price: Mapped[float] = mapped_column(Float)
    active: Mapped[bool] = mapped_column(Boolean, default=True)


class PromoCode(Base):
    __tablename__ = "promo_codes"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(40), unique=True)
    percent: Mapped[float] = mapped_column(Float)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    valid_until: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)


# ---------- Користувачі й майстри (Репозиторій користувачів і майстрів) ----------
class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(String(200), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(200))
    role: Mapped[str] = mapped_column(String(20), index=True)
    name: Mapped[str] = mapped_column(String(200))
    phone: Mapped[str] = mapped_column(String(40), default="")
    totp_secret: Mapped[str | None] = mapped_column(String(64), nullable=True)
    blocked: Mapped[bool] = mapped_column(Boolean, default=False)
    # поля майстра
    verified: Mapped[bool] = mapped_column(Boolean, default=False)
    rating: Mapped[float] = mapped_column(Float, default=0.0)
    rating_count: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)

    skills = relationship("Category", secondary=master_skills)
    districts = relationship("District", secondary=master_districts)


class DeviceToken(Base):
    __tablename__ = "device_tokens"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    token: Mapped[str] = mapped_column(String(500))


class MasterApplication(Base):
    """Анкета майстра (4.1–4.3)."""
    __tablename__ = "master_applications"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    about: Mapped[str] = mapped_column(Text, default="")
    document_keys: Mapped[str] = mapped_column(Text, default="")  # ключі файлів у сховищі через кому
    status: Mapped[str] = mapped_column(String(20), default="На розгляді")
    admin_comment: Mapped[str] = mapped_column(Text, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)
    user = relationship("User")


class Notification(Base):
    """Сповіщення, які Сервіс сповіщень зберігає, якщо FCM не налаштовано (і як історія)."""
    __tablename__ = "notifications"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(40))
    title: Mapped[str] = mapped_column(String(200))
    body: Mapped[str] = mapped_column(Text)
    delivered_push: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)


# ---------- Заявки (Репозиторій заявок) ----------
class ServiceRequest(Base):
    __tablename__ = "requests"
    id: Mapped[int] = mapped_column(primary_key=True)
    client_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    category_id: Mapped[int] = mapped_column(ForeignKey("categories.id"), index=True)  # АЗВ-1: індекси статус/категорія/район
    district_id: Mapped[int] = mapped_column(ForeignKey("districts.id"), index=True)
    address: Mapped[str] = mapped_column(String(300))
    lat: Mapped[float | None] = mapped_column(Float, nullable=True)
    lng: Mapped[float | None] = mapped_column(Float, nullable=True)
    description: Mapped[str] = mapped_column(Text)
    min_price: Mapped[float] = mapped_column(Float)  # збережений діапазон цін (2.3)
    max_price: Mapped[float] = mapped_column(Float)
    final_price: Mapped[float | None] = mapped_column(Float, nullable=True)  # 2.8
    status: Mapped[str] = mapped_column(String(30), default=RequestStatus.NEW, index=True)
    chosen_master_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    assigned_by_operator: Mapped[bool] = mapped_column(Boolean, default=False)
    escalated_to_operator: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=now, onupdate=now)

    client = relationship("User", foreign_keys=[client_id])
    chosen_master = relationship("User", foreign_keys=[chosen_master_id])
    category = relationship("Category")
    district = relationship("District")
    photos = relationship("RequestPhoto", cascade="all, delete-orphan")
    candidates = relationship("Candidate", cascade="all, delete-orphan")
    history = relationship("StatusHistory", cascade="all, delete-orphan", order_by="StatusHistory.id")


class RequestPhoto(Base):
    __tablename__ = "request_photos"
    id: Mapped[int] = mapped_column(primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id", ondelete="CASCADE"))
    file_key: Mapped[str] = mapped_column(String(300))


class StatusHistory(Base):
    __tablename__ = "request_status_history"
    id: Mapped[int] = mapped_column(primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id", ondelete="CASCADE"))
    status: Mapped[str] = mapped_column(String(30))
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)


class Candidate(Base):
    """Майстер, що відгукнувся на заявку (3.3, 3.4)."""
    __tablename__ = "candidates"
    __table_args__ = (UniqueConstraint("request_id", "master_id"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id", ondelete="CASCADE"), index=True)
    master_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    eta_hours: Mapped[float] = mapped_column(Float, default=1.0)  # орієнтовний час робіт
    status: Mapped[str] = mapped_column(String(20), default="Відгукнувся")  # Відгукнувся / Відхилив / Обраний / Не обраний
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)
    master = relationship("User")


class ChatMessage(Base):
    __tablename__ = "chat_messages"
    id: Mapped[int] = mapped_column(primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id", ondelete="CASCADE"), index=True)
    sender_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    text: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)
    sender = relationship("User")


# ---------- Платежі (Репозиторій платежів) ----------
class Payment(Base):
    __tablename__ = "payments"
    id: Mapped[int] = mapped_column(primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id"), index=True)
    order_id: Mapped[str] = mapped_column(String(80), unique=True)
    amount: Mapped[float] = mapped_column(Float)  # сума до оплати клієнтом
    base_price: Mapped[float] = mapped_column(Float)  # остаточна ціна майстра
    discount: Mapped[float] = mapped_column(Float, default=0.0)
    commission: Mapped[float] = mapped_column(Float)  # комісія сервісу (5.2)
    promo_code: Mapped[str | None] = mapped_column(String(40), nullable=True)
    status: Mapped[str] = mapped_column(String(20), default=PaymentStatus.PENDING, index=True)
    liqpay_payment_id: Mapped[str | None] = mapped_column(String(80), nullable=True)
    paid_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    refunded_amount: Mapped[float] = mapped_column(Float, default=0.0)
    payout_status: Mapped[str] = mapped_column(String(30), default="—")  # виплата майстру (5.3)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)
    request = relationship("ServiceRequest")


# ---------- Відгуки й звернення (Репозиторій відгуків і звернень) ----------
class Review(Base):
    __tablename__ = "reviews"
    id: Mapped[int] = mapped_column(primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id"), unique=True)
    client_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    master_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    score: Mapped[int] = mapped_column(Integer)
    text: Mapped[str] = mapped_column(Text, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)
    client = relationship("User", foreign_keys=[client_id])


class SupportTicket(Base):
    __tablename__ = "support_tickets"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    request_id: Mapped[int | None] = mapped_column(ForeignKey("requests.id"), nullable=True)
    kind: Mapped[str] = mapped_column(String(20))  # Питання / Скарга / Гарантія
    text: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(20), default="Відкрите")
    reply: Mapped[str] = mapped_column(Text, default="")
    warranty_decision: Mapped[str] = mapped_column(Text, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)
    user = relationship("User")


# ---------- Журнал аудиту (Репозиторій журналу аудиту) ----------
class AuditRecord(Base):
    """Лише додавання: записи ніколи не змінюються й не видаляються (NFR 7.3)."""
    __tablename__ = "audit_log"
    id: Mapped[int] = mapped_column(primary_key=True)
    actor_id: Mapped[int | None] = mapped_column(Integer, nullable=True)
    action: Mapped[str] = mapped_column(String(80))
    entity: Mapped[str] = mapped_column(String(40))
    entity_id: Mapped[int | None] = mapped_column(Integer, nullable=True)
    details: Mapped[str] = mapped_column(Text, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now, index=True)
