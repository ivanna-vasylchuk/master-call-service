"""Контролер заявок [FastAPI router]: створення, статус, історія, скасування, чат клієнта з майстром."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Role, User
from app.routers.schemas import CompleteIn, FileKeyIn, MessageIn, RequestIn, UploadIn, message_out, request_out
from app.security.auth_dependency import current_user, require_roles
from app.services.request_service import RequestService

router = APIRouter(prefix="/api/requests", tags=["Контролер заявок"])


def _out(svc: RequestService, req, user: User):
    return request_out(req, user, svc.contacts_visible(user, req), svc.photo_urls(req))


@router.get("/catalog")
def catalog(db: Session = Depends(get_db)):
    data = RequestService(db).catalog_data()
    return {
        "categories": [{"id": c.id, "name": c.name, "min_price": c.min_price, "max_price": c.max_price}
                       for c in data["categories"]],
        "cities": [{"id": c.id, "name": c.name, "districts": [{"id": d.id, "name": d.name} for d in c.districts]}
                   for c in data["cities"]],
    }


@router.post("")
def create(body: RequestIn, user: User = Depends(require_roles(Role.CLIENT)), db: Session = Depends(get_db)):
    svc = RequestService(db)
    return _out(svc, svc.create(user, body.category_id, body.address, body.description, body.district_id), user)


@router.get("")
def history(user: User = Depends(current_user), db: Session = Depends(get_db)):
    svc = RequestService(db)
    return [_out(svc, r, user) for r in svc.history_for(user)]


@router.get("/{request_id}")
def get_one(request_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    svc = RequestService(db)
    return _out(svc, svc.get_for(user, request_id), user)


@router.post("/{request_id}/photos/upload-url")
def photo_upload_url(request_id: int, body: UploadIn, user: User = Depends(require_roles(Role.CLIENT)),
                     db: Session = Depends(get_db)):
    return RequestService(db).photo_upload_url(user, request_id, body.filename, body.content_type)


@router.post("/{request_id}/photos")
def attach_photo(request_id: int, body: FileKeyIn, user: User = Depends(require_roles(Role.CLIENT)),
                 db: Session = Depends(get_db)):
    RequestService(db).attach_photo(user, request_id, body.file_key)
    return {"ok": True}


@router.post("/{request_id}/cancel")
def cancel(request_id: int, user: User = Depends(require_roles(Role.CLIENT)), db: Session = Depends(get_db)):
    svc = RequestService(db)
    return _out(svc, svc.cancel(user, request_id), user)


@router.post("/{request_id}/complete")
def complete(request_id: int, body: CompleteIn, user: User = Depends(require_roles(Role.MASTER)),
             db: Session = Depends(get_db)):
    svc = RequestService(db)
    return _out(svc, svc.complete(user, request_id, body.final_price), user)


@router.get("/{request_id}/messages")
def messages(request_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return [message_out(m) for m in RequestService(db).messages(user, request_id)]


@router.post("/{request_id}/messages")
def send_message(request_id: int, body: MessageIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return message_out(RequestService(db).send_message(user, request_id, body.text))
