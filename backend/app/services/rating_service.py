"""Сервіс рейтингу і відгуків [Python-клас]: відгуки, перерахунок рейтингу майстра.

Через Репозиторій заявок перевіряє, чи відгук залишає клієнт цього виконаного й оплаченого
замовлення; після перерахунку зберігає рейтинг через Репозиторій користувачів і майстрів."""
from sqlalchemy.orm import Session

from app.models import RequestStatus, Review, User
from app.repositories.request_repository import RequestRepository
from app.repositories.review_support_repository import ReviewSupportRepository
from app.repositories.user_repository import UserRepository
from app.services.errors import require


class RatingService:
    def __init__(self, db: Session):
        self.db = db
        self.reviews = ReviewSupportRepository(db)
        self.requests = RequestRepository(db)
        self.users = UserRepository(db)

    # 6.1, 6.2
    def leave_review(self, client: User, request_id: int, score: int, text: str) -> Review:
        req = self.requests.get(request_id)
        require(req is not None, "Заявку не знайдено", 404)
        require(req.client_id == client.id, "Відгук залишає лише клієнт цієї заявки", 403)
        require(req.status == RequestStatus.PAID, "Відгук можна залишити після виконання й оплати")
        require(1 <= score <= 5, "Оцінка від 1 до 5")
        require(self.reviews.review_for_request(req.id) is None, "Відгук на цю заявку вже є")
        review = self.reviews.add_review(Review(request_id=req.id, client_id=client.id,
                                                master_id=req.chosen_master_id, score=score, text=text))
        avg, cnt = self.reviews.master_stats(req.chosen_master_id)
        self.users.save_rating(self.users.get(req.chosen_master_id), round(avg, 2), cnt)
        self.db.commit()
        return review

    # 6.3
    def master_reviews(self, master_id: int) -> dict:
        master = self.users.get(master_id)
        require(master is not None, "Майстра не знайдено", 404)
        return {"master": master, "reviews": self.reviews.reviews_for_master(master_id)}
