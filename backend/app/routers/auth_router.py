"""Контролер автентифікації [FastAPI router]: реєстрація, вхід, 2FA, профіль."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User
from app.routers.schemas import LoginIn, MasterProfileIn, ProfileIn, RegisterIn, TokenIn, me_out
from app.security.auth_dependency import create_token, current_user
from app.services.user_service import UserService

router = APIRouter(prefix="/api/auth", tags=["Контролер автентифікації"])


@router.post("/register")
def register(body: RegisterIn, db: Session = Depends(get_db)):
    user = UserService(db).register(body.email, body.password, body.name, body.phone, body.role)
    return {"token": create_token(user), "user": me_out(user)}


@router.post("/login")
def login(body: LoginIn, db: Session = Depends(get_db)):
    user = UserService(db).login(body.email, body.password, body.totp_code)
    return {"token": create_token(user), "user": me_out(user)}


@router.get("/me")
def me(user: User = Depends(current_user)):
    return me_out(user)


@router.put("/me")
def update_me(body: ProfileIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return me_out(UserService(db).update_profile(user, body.name, body.phone, body.password))


@router.put("/me/master-profile")
def update_master_profile(body: MasterProfileIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return me_out(UserService(db).update_master_profile(user, body.category_ids, body.district_ids))


@router.post("/me/2fa")
def setup_2fa(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return UserService(db).setup_2fa(user)


@router.post("/me/device-token")
def device_token(body: TokenIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    UserService(db).add_device_token(user, body.token)
    return {"ok": True}


@router.get("/me/notifications")
def notifications(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return [{"id": n.id, "kind": n.kind, "title": n.title, "body": n.body, "at": n.created_at,
             "push": n.delivered_push} for n in UserService(db).notifications(user)]
