"""Контролер адміністрування [FastAPI router]: каталог, промокоди, блокування, журнал аудиту."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Role, User
from app.routers.schemas import CategoryIn, NameIn, PromoIn, me_out
from app.security.auth_dependency import require_roles
from app.services.admin_service import AdminService

router = APIRouter(prefix="/api/admin", tags=["Контролер адміністрування"])
admin_only = require_roles(Role.ADMIN)


def cat_out(c):
    return {"id": c.id, "name": c.name, "min_price": c.min_price, "max_price": c.max_price, "active": c.active}


@router.get("/categories")
def categories(user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return [cat_out(c) for c in AdminService(db).all_categories()]


@router.post("/categories")
def create_category(body: CategoryIn, user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return cat_out(AdminService(db).save_category(None, body.name, body.min_price, body.max_price, body.active))


@router.put("/categories/{category_id}")
def update_category(category_id: int, body: CategoryIn, user: User = Depends(admin_only),
                    db: Session = Depends(get_db)):
    return cat_out(AdminService(db).save_category(category_id, body.name, body.min_price, body.max_price,
                                                  body.active))


@router.get("/cities")
def cities(user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return [{"id": c.id, "name": c.name, "districts": [{"id": d.id, "name": d.name} for d in c.districts]}
            for c in AdminService(db).cities()]


@router.post("/cities")
def add_city(body: NameIn, user: User = Depends(admin_only), db: Session = Depends(get_db)):
    c = AdminService(db).add_city(body.name)
    return {"id": c.id, "name": c.name}


@router.post("/cities/{city_id}/districts")
def add_district(city_id: int, body: NameIn, user: User = Depends(admin_only), db: Session = Depends(get_db)):
    d = AdminService(db).add_district(city_id, body.name)
    return {"id": d.id, "name": d.name}


def promo_out(p):
    return {"id": p.id, "code": p.code, "percent": p.percent, "active": p.active, "valid_until": p.valid_until}


@router.get("/promo-codes")
def promos(user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return [promo_out(p) for p in AdminService(db).promos()]


@router.post("/promo-codes")
def create_promo(body: PromoIn, user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return promo_out(AdminService(db).save_promo(None, body.code, body.percent, body.active, body.valid_until))


@router.put("/promo-codes/{promo_id}")
def update_promo(promo_id: int, body: PromoIn, user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return promo_out(AdminService(db).save_promo(promo_id, body.code, body.percent, body.active, body.valid_until))


@router.get("/users")
def users(role: str | None = None, user: User = Depends(require_roles(*Role.STAFF)), db: Session = Depends(get_db)):
    return [me_out(u) for u in AdminService(db).users_list(role)]


@router.post("/users/{user_id}/block")
def block(user_id: int, user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return me_out(AdminService(db).set_blocked(user, user_id, True))


@router.post("/users/{user_id}/unblock")
def unblock(user_id: int, user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return me_out(AdminService(db).set_blocked(user, user_id, False))


@router.get("/audit")
def audit(user: User = Depends(admin_only), db: Session = Depends(get_db)):
    return [{"id": a.id, "actor_id": a.actor_id, "action": a.action, "entity": a.entity, "entity_id": a.entity_id,
             "details": a.details, "at": a.created_at} for a in AdminService(db).audit_log()]


@router.post("/reset-demo")
def reset_demo(user: User = Depends(admin_only), db: Session = Depends(get_db)):
    """Повертає демо-дані до початкового стану (лише адміністратор)."""
    return AdminService(db).reset_demo(user)
