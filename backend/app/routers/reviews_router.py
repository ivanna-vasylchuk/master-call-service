"""Контролер відгуків [FastAPI router]: відгуки, оцінки, рейтинг."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Role, User
from app.routers.schemas import ReviewIn, user_out
from app.security.auth_dependency import current_user, require_roles
from app.services.rating_service import RatingService

router = APIRouter(prefix="/api/reviews", tags=["Контролер відгуків"])


@router.post("/requests/{request_id}")
def leave_review(request_id: int, body: ReviewIn, user: User = Depends(require_roles(Role.CLIENT)),
                 db: Session = Depends(get_db)):
    r = RatingService(db).leave_review(user, request_id, body.score, body.text)
    return {"id": r.id, "score": r.score, "text": r.text}


@router.get("/masters/{master_id}")
def master_reviews(master_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    data = RatingService(db).master_reviews(master_id)
    return {"master": user_out(data["master"]),
            "reviews": [{"score": r.score, "text": r.text, "client": r.client.name, "at": r.created_at}
                        for r in data["reviews"]]}
