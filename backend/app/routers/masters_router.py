"""Контролер майстрів [FastAPI router]: прийняття заявки майстром, перегляд кандидатів, вибір майстра
клієнтом, ручне призначення, подання й розгляд анкет."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Role, User
from app.routers.schemas import (
    AcceptIn, ApplicationIn, DecisionIn, UploadIn, candidate_out, request_out, user_out,
)
from app.security.auth_dependency import current_user, require_roles, require_service
from app.services.matching_service import MatchingService
from app.services.verification_service import VerificationService

router = APIRouter(prefix="/api/masters", tags=["Контролер майстрів"])


def _brief(req, user):
    return request_out(req, user, show_contacts=False)


# --- підбір майстра ---
@router.get("")
def masters_of_district(category_id: int, district_id: int, db: Session = Depends(get_db),
                        user: User = Depends(current_user)):
    return [user_out(m) for m in MatchingService(db).masters_of_district(category_id, district_id)]


@router.get("/requests/new")
def new_requests(user: User = Depends(require_roles(Role.MASTER)), db: Session = Depends(get_db)):
    return [_brief(r, user) for r in MatchingService(db).new_requests_for(user)]


@router.post("/requests/{request_id}/accept")
def accept(request_id: int, body: AcceptIn, user: User = Depends(require_roles(Role.MASTER)),
           db: Session = Depends(get_db)):
    return candidate_out(MatchingService(db).accept(user, request_id, body.eta_hours))


@router.post("/requests/{request_id}/decline")
def decline(request_id: int, user: User = Depends(require_roles(Role.MASTER)), db: Session = Depends(get_db)):
    MatchingService(db).decline(user, request_id)
    return {"ok": True}


@router.get("/requests/{request_id}/candidates")
def candidates(request_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return [candidate_out(c) for c in MatchingService(db).candidates(user, request_id)]


@router.post("/requests/{request_id}/choose/{master_id}")
def choose(request_id: int, master_id: int, user: User = Depends(require_roles(Role.CLIENT)),
           db: Session = Depends(get_db)):
    req = MatchingService(db).choose(user, request_id, master_id)
    return request_out(req, user, show_contacts=True)


# --- оператор: заявки без майстра й ручне призначення ---
@router.get("/requests/open")
def open_requests(user: User = Depends(require_roles(*Role.STAFF)), db: Session = Depends(get_db)):
    svc = MatchingService(db)
    return [request_out(r, user, show_contacts=True) for r in svc.open_requests()]


@router.post("/requests/{request_id}/assign/{master_id}")
def assign(request_id: int, master_id: int, user: User = Depends(require_roles(*Role.STAFF)),
           db: Session = Depends(get_db)):
    return request_out(MatchingService(db).assign_manually(user, request_id, master_id), user, show_contacts=True)


@router.post("/unassigned-check", dependencies=[Depends(require_service)])
def unassigned_check(db: Session = Depends(get_db)):
    """Викликає Планувальник фонових задач: заявки без майстра понад 30 хв -> оператору."""
    return {"escalated": MatchingService(db).escalate_unassigned()}


# --- анкети майстрів (верифікація) ---
@router.post("/application/upload-url")
def document_upload_url(body: UploadIn, user: User = Depends(require_roles(Role.MASTER)),
                        db: Session = Depends(get_db)):
    return VerificationService(db).document_upload_url(user, body.filename, body.content_type)


def _app_out(svc: VerificationService, a):
    return {"id": a.id, "master": user_out(a.user, with_phone=True), "about": a.about, "status": a.status,
            "admin_comment": a.admin_comment, "documents": svc.document_urls(a), "created_at": a.created_at,
            "skills": [c.name for c in a.user.skills], "districts": [d.name for d in a.user.districts]}


@router.post("/application")
def submit_application(body: ApplicationIn, user: User = Depends(require_roles(Role.MASTER)),
                       db: Session = Depends(get_db)):
    svc = VerificationService(db)
    return _app_out(svc, svc.submit(user, body.about, body.document_keys))


@router.get("/application")
def my_application(user: User = Depends(require_roles(Role.MASTER)), db: Session = Depends(get_db)):
    svc = VerificationService(db)
    a = svc.my_application(user)
    return _app_out(svc, a) if a else None


@router.get("/applications")
def applications(status: str | None = None, user: User = Depends(require_roles(Role.ADMIN)),
                 db: Session = Depends(get_db)):
    svc = VerificationService(db)
    return [_app_out(svc, a) for a in svc.applications(status)]


@router.post("/applications/{app_id}/decision")
def decide(app_id: int, body: DecisionIn, user: User = Depends(require_roles(Role.ADMIN)),
           db: Session = Depends(get_db)):
    svc = VerificationService(db)
    return _app_out(svc, svc.decide(user, app_id, body.approve, body.comment))
