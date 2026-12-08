"""Сервіс заявок [Python-клас]: статуси, скасування, ціни категорії, адреса й зона обслуговування,
«Виконано» й остаточна ціна в межах діапазону, чат."""
from sqlalchemy.orm import Session

from app.adapters.file_storage_adapter import FileStorageAdapter
from app.adapters.geocoding_adapter import GeocodingAdapter
from app.adapters.task_publisher import TaskPublisher
from app.models import ChatMessage, RequestStatus, Role, ServiceRequest, User
from app.repositories.catalog_repository import CatalogRepository
from app.repositories.request_repository import RequestRepository
from app.services.audit_log import AuditLog
from app.services.errors import require
from app.services.matching_service import MatchingService

ALLOWED_PHOTO_TYPES = {"image/jpeg", "image/png", "image/webp", "image/heic"}


class RequestService:
    def __init__(self, db: Session):
        self.db = db
        self.requests = RequestRepository(db)
        self.catalog = CatalogRepository(db)
        self.geocoding = GeocodingAdapter()
        self.files = FileStorageAdapter()
        self.publisher = TaskPublisher()
        self.audit = AuditLog(db)

    # 2.3 — каталог для екрана створення заявки
    def catalog_data(self) -> dict:
        return {"categories": self.catalog.categories(), "cities": self.catalog.cities()}

    def get_for(self, user: User, request_id: int) -> ServiceRequest:
        req = self.requests.get(request_id)
        require(req is not None, "Заявку не знайдено", 404)
        allowed = (req.client_id == user.id or req.chosen_master_id == user.id or user.role in Role.STAFF
                   or (user.role == Role.MASTER and req.status in (RequestStatus.NEW, RequestStatus.HAS_CANDIDATES)))
        require(allowed, "Немає доступу до цієї заявки", 403)
        return req

    # 2.1, 2.3, 2.7 — створення заявки
    def create(self, client: User, category_id: int, address: str, description: str,
               district_id: int | None) -> ServiceRequest:
        require(client.role == Role.CLIENT, "Заявки створюють клієнти", 403)
        category = self.catalog.category(category_id)
        require(category is not None and category.active, "Оберіть категорію з каталогу")
        require(address.strip() and description.strip(), "Вкажіть адресу й опис несправності")

        lat = lng = None
        district = None
        geo = self.geocoding.geocode(address)
        if geo:
            lat, lng = geo["lat"], geo["lng"]
            if geo.get("district"):
                district = self.catalog.district_by_name(geo["district"])
        if district is None and district_id:
            district = self.catalog.district(district_id)
        require(district is not None, "Адреса поза зоною обслуговування: оберіть район зі списку")

        req = self.requests.add(ServiceRequest(
            client_id=client.id, category_id=category.id, district_id=district.id, address=address.strip(),
            lat=lat, lng=lng, description=description.strip(),
            min_price=category.min_price, max_price=category.max_price, status=RequestStatus.NEW))
        self.audit.record(client.id, "request_created", "request", req.id, category=category.name,
                          district=district.name)
        self.db.commit()
        MatchingService(self.db).announce_new_request(req)  # 10.2: сповістити майстрів району
        return req

    # 2.2 — фото несправності: телефон завантажує файл напряму в сховище за тимчасовим посиланням
    def photo_upload_url(self, client: User, request_id: int, filename: str, content_type: str) -> dict:
        req = self.get_for(client, request_id)
        require(req.client_id == client.id, "Фото додає автор заявки", 403)
        require(content_type in ALLOWED_PHOTO_TYPES, "Підтримуються лише фото (jpeg, png, webp, heic)")
        key = self.files.new_key(f"requests/{req.id}", filename)
        return {"upload_url": self.files.upload_url(key, content_type), "file_key": key}

    def attach_photo(self, client: User, request_id: int, file_key: str) -> None:
        req = self.get_for(client, request_id)
        require(req.client_id == client.id and file_key.startswith(f"requests/{req.id}/"), "Невірний файл", 403)
        self.requests.add_photo(req, file_key)
        self.db.commit()

    def photo_urls(self, req: ServiceRequest) -> list[str]:
        return [self.files.download_url(p.file_key) for p in req.photos]

    # 2.5 — історія заявок
    def history_for(self, user: User) -> list[ServiceRequest]:
        if user.role == Role.CLIENT:
            return self.requests.for_client(user.id)
        if user.role == Role.MASTER:
            return self.requests.for_master(user.id)
        return self.requests.all()

    # 2.6 — скасування
    def cancel(self, client: User, request_id: int) -> ServiceRequest:
        req = self.get_for(client, request_id)
        require(req.client_id == client.id, "Скасувати може лише автор заявки", 403)
        # бізнес-правило use-case «Створення заявки»: скасувати можна, доки заявка не «Підтверджена» (майстра обрано)
        require(req.status in (RequestStatus.NEW, RequestStatus.HAS_CANDIDATES),
                "Заявку вже підтверджено: скасувати її можна через підтримку")
        self.requests.set_status(req, RequestStatus.CANCELLED)
        self.audit.record(client.id, "request_cancelled", "request", req.id)
        self.db.commit()
        if req.chosen_master_id:
            self.publisher.notify(req.chosen_master_id, "status", "Заявку скасовано",
                                  f"Клієнт скасував заявку №{req.id}")
        return req

    # 2.8 — «Виконано» й остаточна ціна в межах діапазону
    def complete(self, master: User, request_id: int, final_price: float) -> ServiceRequest:
        req = self.get_for(master, request_id)
        require(req.chosen_master_id == master.id, "Позначити виконання може лише обраний майстер", 403)
        require(req.status == RequestStatus.MASTER_CHOSEN, "Заявка не в роботі")
        require(req.min_price <= final_price <= req.max_price,
                f"Остаточна ціна має бути в межах {req.min_price:.0f}–{req.max_price:.0f} грн")
        req.final_price = final_price
        self.requests.set_status(req, RequestStatus.DONE)
        self.audit.record(master.id, "request_done", "request", req.id, final_price=final_price)
        self.db.commit()
        self.publisher.notify(req.client_id, "status", "Роботу виконано",
                              f"Заявка №{req.id}: остаточна ціна {final_price:.0f} грн. Можна оплатити.")
        return req

    # 3.5, 10.4 — чат клієнта з майстром
    def messages(self, user: User, request_id: int) -> list[ChatMessage]:
        req = self.get_for(user, request_id)
        require(user.id in (req.client_id, req.chosen_master_id) or user.role in Role.STAFF,
                "Чат доступний клієнту й обраному майстру", 403)
        return self.requests.messages(req.id)

    def send_message(self, user: User, request_id: int, text: str) -> ChatMessage:
        req = self.get_for(user, request_id)
        require(user.id in (req.client_id, req.chosen_master_id), "Чат доступний клієнту й обраному майстру", 403)
        require(req.chosen_master_id is not None, "Чат відкривається після вибору майстра")
        require(text.strip(), "Порожнє повідомлення")
        msg = self.requests.add_message(ChatMessage(request_id=req.id, sender_id=user.id, text=text.strip()))
        self.db.commit()
        other = req.chosen_master_id if user.id == req.client_id else req.client_id
        self.publisher.notify(other, "chat", "Нове повідомлення", f"Заявка №{req.id}: {text.strip()[:80]}")
        return msg

    def contacts_visible(self, user: User, req: ServiceRequest) -> bool:
        """3.8 — телефон клієнта бачить лише обраний майстер (і персонал)."""
        return user.id == req.client_id or user.id == req.chosen_master_id or user.role in Role.STAFF
