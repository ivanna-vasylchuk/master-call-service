"""Контролер підтримки [FastAPI router]: звернення, скарги, гарантії."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Role, SupportTicket, User
from app.routers.schemas import ReplyIn, TicketIn
from app.security.auth_dependency import current_user, require_roles
from app.services.support_service import SupportService

router = APIRouter(prefix="/api/support", tags=["Контролер підтримки"])


def ticket_out(t: SupportTicket) -> dict:
    return {"id": t.id, "kind": t.kind, "text": t.text, "status": t.status, "reply": t.reply,
            "request_id": t.request_id, "warranty_decision": t.warranty_decision,
            "user": {"id": t.user.id, "name": t.user.name, "role": t.user.role}, "created_at": t.created_at}


@router.post("/tickets")
def create(body: TicketIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return ticket_out(SupportService(db).create(user, body.kind, body.text, body.request_id))


@router.get("/tickets")
def list_tickets(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return [ticket_out(t) for t in SupportService(db).list_for(user)]


@router.post("/tickets/{ticket_id}/reply")
def reply(ticket_id: int, body: ReplyIn, user: User = Depends(require_roles(*Role.STAFF)),
          db: Session = Depends(get_db)):
    return ticket_out(SupportService(db).reply(user, ticket_id, body.reply, body.close))
