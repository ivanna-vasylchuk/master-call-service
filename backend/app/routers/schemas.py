"""Вхідні дані API та перетворення об'єктів у JSON (шар представлення)."""
from datetime import datetime

from pydantic import BaseModel, Field

from app.models import Candidate, ChatMessage, ServiceRequest, User


class RegisterIn(BaseModel):
    email: str
    password: str
    name: str
    phone: str = ""
    role: str = "client"


class LoginIn(BaseModel):
    email: str
    password: str
    totp_code: str | None = None


class ProfileIn(BaseModel):
    name: str | None = None
    phone: str | None = None
    password: str | None = None


class MasterProfileIn(BaseModel):
    category_ids: list[int]
    district_ids: list[int]


class TokenIn(BaseModel):
    token: str


class RequestIn(BaseModel):
    category_id: int
    address: str
    description: str
    district_id: int | None = None


class UploadIn(BaseModel):
    filename: str
    content_type: str


class FileKeyIn(BaseModel):
    file_key: str


class CompleteIn(BaseModel):
    final_price: float


class MessageIn(BaseModel):
    text: str


class AcceptIn(BaseModel):
    eta_hours: float = Field(1.0, gt=0, le=72)


class ApplicationIn(BaseModel):
    about: str = ""
    document_keys: list[str]


class DecisionIn(BaseModel):
    approve: bool
    comment: str = ""


class CheckoutIn(BaseModel):
    promo_code: str | None = None


class RefundIn(BaseModel):
    amount: float | None = None


class ReviewIn(BaseModel):
    score: int
    text: str = ""


class TicketIn(BaseModel):
    kind: str
    text: str
    request_id: int | None = None


class ReplyIn(BaseModel):
    reply: str
    close: bool = True


class CategoryIn(BaseModel):
    name: str
    min_price: float
    max_price: float
    active: bool = True


class NameIn(BaseModel):
    name: str


class PromoIn(BaseModel):
    code: str
    percent: float
    active: bool = True
    valid_until: datetime | None = None


def user_out(u: User, with_phone: bool = False) -> dict:
    d = {"id": u.id, "name": u.name, "role": u.role, "rating": u.rating, "rating_count": u.rating_count,
         "verified": u.verified}
    if with_phone:
        d["phone"] = u.phone
    return d


def me_out(u: User) -> dict:
    return {**user_out(u, with_phone=True), "email": u.email, "blocked": u.blocked,
            "two_factor": bool(u.totp_secret),
            "skills": [{"id": c.id, "name": c.name} for c in u.skills],
            "districts": [{"id": d.id, "name": d.name} for d in u.districts]}


def candidate_out(c: Candidate) -> dict:
    return {"master": user_out(c.master), "eta_hours": c.eta_hours, "status": c.status}


def request_out(r: ServiceRequest, viewer: User, show_contacts: bool, photos: list[str] | None = None) -> dict:
    return {
        "id": r.id, "status": r.status, "category": {"id": r.category.id, "name": r.category.name},
        "district": {"id": r.district.id, "name": r.district.name},
        "address": r.address if show_contacts else r.district.name, "description": r.description,
        "min_price": r.min_price, "max_price": r.max_price, "final_price": r.final_price,
        "client": user_out(r.client, with_phone=show_contacts),
        "chosen_master": user_out(r.chosen_master, with_phone=show_contacts) if r.chosen_master else None,
        "assigned_by_operator": r.assigned_by_operator, "escalated_to_operator": r.escalated_to_operator,
        "created_at": r.created_at, "photos": photos or [],
        "history": [{"status": h.status, "at": h.created_at} for h in r.history],
        "my_candidate_status": next((c.status for c in r.candidates if c.master_id == viewer.id), None),
        "candidates_count": len([c for c in r.candidates if c.status == "Відгукнувся"]),
    }


def message_out(m: ChatMessage) -> dict:
    return {"id": m.id, "sender_id": m.sender_id, "sender": m.sender.name, "text": m.text, "at": m.created_at}
