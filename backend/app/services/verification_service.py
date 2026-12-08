"""Сервіс верифікації [Python-клас]: анкети майстрів, рішення адміністратора (4.1–4.3)."""
from sqlalchemy.orm import Session

from app.adapters.file_storage_adapter import FileStorageAdapter
from app.models import MasterApplication, Role, User
from app.repositories.user_repository import UserRepository
from app.services.errors import require

ALLOWED_DOC_TYPES = {"image/jpeg", "image/png", "image/webp", "application/pdf"}


class VerificationService:
    def __init__(self, db: Session):
        self.db = db
        self.users = UserRepository(db)
        self.files = FileStorageAdapter()

    def document_upload_url(self, master: User, filename: str, content_type: str) -> dict:
        require(master.role == Role.MASTER, "Лише для майстрів", 403)
        require(content_type in ALLOWED_DOC_TYPES, "Підтримуються фото або PDF")
        key = self.files.new_key(f"documents/{master.id}", filename)
        return {"upload_url": self.files.upload_url(key, content_type), "file_key": key}

    # 4.1 — подання анкети
    def submit(self, master: User, about: str, document_keys: list[str]) -> MasterApplication:
        require(master.role == Role.MASTER, "Лише для майстрів", 403)
        require(not master.verified, "Ви вже верифіковані")
        last = self.users.latest_application(master.id)
        require(last is None or last.status != "На розгляді", "Анкета вже на розгляді")
        require(master.skills and master.districts, "Спочатку вкажіть навички й райони в профілі")
        require(document_keys and all(k.startswith(f"documents/{master.id}/") for k in document_keys),
                "Додайте хоча б один документ")
        app = self.users.add_application(MasterApplication(user_id=master.id, about=about,
                                                           document_keys=",".join(document_keys)))
        self.db.commit()
        return app

    def my_application(self, master: User) -> MasterApplication | None:
        return self.users.latest_application(master.id)

    def applications(self, status: str | None = None) -> list[MasterApplication]:
        return self.users.applications(status)

    def document_urls(self, app: MasterApplication) -> list[str]:
        return [self.files.download_url(k) for k in app.document_keys.split(",") if k]

    # 4.2, 4.3 — розгляд анкети і позначка верифікації
    def decide(self, admin: User, app_id: int, approve: bool, comment: str) -> MasterApplication:
        app = self.users.get_application(app_id)
        require(app is not None, "Анкету не знайдено", 404)
        require(app.status == "На розгляді", "Анкету вже розглянуто")
        app.status = "Схвалено" if approve else "Відхилено"
        app.admin_comment = comment
        app.user.verified = approve
        self.db.commit()
        return app
