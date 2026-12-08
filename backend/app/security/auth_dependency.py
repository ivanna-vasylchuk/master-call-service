"""Модуль автентифікації та авторизації [FastAPI Depends, JWT].

Перевіряє токен і роль користувача на захищених маршрутах (АЗВ-6).
"""
from datetime import datetime, timedelta, timezone

import jwt
from fastapi import Depends, Header, HTTPException
from sqlalchemy.orm import Session

from app.config import settings
from app.db import get_db
from app.models import User
from app.repositories.user_repository import UserRepository


def create_token(user: User) -> str:
    payload = {"sub": str(user.id), "role": user.role,
               "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.jwt_ttl_minutes)}
    return jwt.encode(payload, settings.jwt_secret, algorithm="HS256")


def current_user(authorization: str = Header(default=""), db: Session = Depends(get_db)) -> User:
    if not authorization.lower().startswith("bearer "):
        raise HTTPException(401, "Потрібно увійти")
    try:
        payload = jwt.decode(authorization[7:], settings.jwt_secret, algorithms=["HS256"])
    except jwt.PyJWTError:
        raise HTTPException(401, "Токен недійсний або прострочений")
    user = UserRepository(db).get(int(payload["sub"]))
    if user is None:
        raise HTTPException(401, "Користувача не знайдено")
    if user.blocked:
        raise HTTPException(403, "Користувача заблоковано")
    return user


def require_roles(*roles: str):
    def checker(user: User = Depends(current_user)) -> User:
        if user.role not in roles:
            raise HTTPException(403, "Недостатньо прав для цієї дії")
        return user
    return checker


def require_service(x_service_token: str = Header(default="")) -> None:
    """Виклики Планувальника фонових задач (JSON/HTTPS) мають службовий токен."""
    if x_service_token != settings.service_token:
        raise HTTPException(403, "Лише для планувальника фонових задач")
