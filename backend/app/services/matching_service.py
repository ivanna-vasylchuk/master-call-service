"""Сервіс підбору майстрів [Python-клас]: кандидати за категорією й районом, вибір, нові заявки майстрам
за навичками й районом, ручне призначення заявок без майстра понад 30 хв, приховування телефону,
сповіщення майстрів (обрали вас / іншого)."""
from datetime import timedelta

from sqlalchemy.orm import Session

from app.adapters.task_publisher import TaskPublisher
from app.config import settings
from app.models import Candidate, RequestStatus, Role, ServiceRequest, User, now
from app.repositories.request_repository import RequestRepository
from app.repositories.user_repository import UserRepository
from app.services.audit_log import AuditLog
from app.services.errors import require


class MatchingService:
    def __init__(self, db: Session):
        self.db = db
        self.users = UserRepository(db)
        self.requests = RequestRepository(db)
        self.publisher = TaskPublisher()
        self.audit = AuditLog(db)

    def _request(self, request_id: int) -> ServiceRequest:
        req = self.requests.get(request_id)
        require(req is not None, "Заявку не знайдено", 404)
        return req

    # 10.2 — викликається Сервісом заявок після створення (у межах шару бізнес-логіки)
    def announce_new_request(self, req: ServiceRequest) -> int:
        masters = self.users.masters_for(req.category_id, req.district_id)
        for m in masters:
            self.publisher.notify(m.id, "new_request", "Нова заявка у вашому районі",
                                  f"Заявка №{req.id}: {req.description[:80]}")
        if not masters:  # розширення 7а use-case «Створення заявки»: немає майстрів — сповіщення оператору
            req.escalated_to_operator = True
            self.audit.record(None, "escalated_to_operator", "request", req.id, reason="no_masters")
            for op in self.users.list_users(Role.OPERATOR):
                self.publisher.notify(op.id, "unassigned", "Немає майстрів для заявки",
                                      f"Заявка №{req.id}: у районі немає майстрів з потрібною навичкою")
            self.db.commit()
        return len(masters)

    # 3.1 — список майстрів району
    def masters_of_district(self, category_id: int, district_id: int) -> list[User]:
        return self.users.masters_for(category_id, district_id)

    # 3.7 — нові заявки за навичками й районом
    def new_requests_for(self, master: User) -> list[ServiceRequest]:
        require(master.verified, "Спочатку пройдіть верифікацію: подайте анкету", 403)
        reqs = self.requests.open_for([c.id for c in master.skills], [d.id for d in master.districts])
        declined = {c.request_id for r in reqs for c in r.candidates if c.master_id == master.id}
        return [r for r in reqs if r.id not in declined]

    # 3.3, 3.4 — прийняти (з орієнтовним часом) або відхилити
    def accept(self, master: User, request_id: int, eta_hours: float) -> Candidate:
        require(master.verified, "Лише верифіковані майстри можуть приймати заявки", 403)
        req = self._request(request_id)
        require(req.status != RequestStatus.CANCELLED, "Заявку скасовано клієнтом")  # розширення 7а
        require(req.status in (RequestStatus.NEW, RequestStatus.HAS_CANDIDATES), "Заявка вже неактивна")  # 7б
        require(req.category in master.skills and req.district in master.districts,
                "Заявка не відповідає вашим навичкам чи району", 403)
        require(self.requests.candidate(req.id, master.id) is None, "Ви вже відгукнулися на цю заявку")
        cand = self.requests.add_candidate(Candidate(request_id=req.id, master_id=master.id, eta_hours=eta_hours))
        if req.status == RequestStatus.NEW:
            self.requests.set_status(req, RequestStatus.HAS_CANDIDATES)
        self.audit.record(master.id, "master_accepted", "request", req.id, eta_hours=eta_hours)
        self.db.commit()
        self.publisher.notify(req.client_id, "status", "Є кандидат на вашу заявку",
                              f"Майстер {master.name} готовий виконати заявку №{req.id}")
        return cand

    def decline(self, master: User, request_id: int) -> None:
        req = self._request(request_id)
        cand = self.requests.candidate(req.id, master.id)
        if cand is None:
            self.requests.add_candidate(Candidate(request_id=req.id, master_id=master.id, status="Відхилив"))
        else:
            require(cand.status == "Відгукнувся", "Цю заявку вже не можна відхилити")
            cand.status = "Відхилив"
        self.audit.record(master.id, "master_declined", "request", req.id)
        self.db.commit()

    # 3.1 — кандидати в заявці для клієнта, з рейтингом
    def candidates(self, client: User, request_id: int) -> list[Candidate]:
        req = self._request(request_id)
        require(req.client_id == client.id or client.role in Role.STAFF, "Це не ваша заявка", 403)
        return [c for c in self.requests.candidates(req.id) if c.status != "Відхилив"]

    # 3.2, 3.8, 10.3 — вибір майстра клієнтом
    def choose(self, client: User, request_id: int, master_id: int) -> ServiceRequest:
        req = self._request(request_id)
        require(req.client_id == client.id, "Це не ваша заявка", 403)
        require(req.status == RequestStatus.HAS_CANDIDATES, "Обрати майстра можна, коли є кандидати")
        chosen = self.requests.candidate(req.id, master_id)
        require(chosen is not None and chosen.status == "Відгукнувся", "Цей майстер не є кандидатом")
        self._assign(req, master_id, client.id, by_operator=False)
        return req

    # 3.6 — ручне призначення оператором
    def assign_manually(self, operator: User, request_id: int, master_id: int) -> ServiceRequest:
        req = self._request(request_id)
        require(req.status in (RequestStatus.NEW, RequestStatus.HAS_CANDIDATES), "Заявка вже має майстра")
        master = self.users.get(master_id)
        require(master is not None and master.role == Role.MASTER and master.verified and not master.blocked,
                "Оберіть верифікованого майстра")
        if self.requests.candidate(req.id, master_id) is None:
            self.requests.add_candidate(Candidate(request_id=req.id, master_id=master_id, eta_hours=1))
        self._assign(req, master_id, operator.id, by_operator=True)
        return req

    def _assign(self, req: ServiceRequest, master_id: int, actor_id: int, by_operator: bool) -> None:
        for c in self.requests.candidates(req.id):
            if c.master_id == master_id:
                c.status = "Обраний"
            elif c.status == "Відгукнувся":
                c.status = "Не обраний"
        req.chosen_master_id = master_id
        req.assigned_by_operator = by_operator
        req.escalated_to_operator = False
        self.requests.set_status(req, RequestStatus.MASTER_CHOSEN)
        self.audit.record(actor_id, "master_assigned" if by_operator else "master_chosen", "request", req.id,
                          master_id=master_id)
        self.db.commit()
        self.publisher.notify(master_id, "chosen", "Вас обрали!",
                              f"Заявка №{req.id}: тепер вам доступні контакти клієнта")
        for c in self.requests.candidates(req.id):
            if c.status == "Не обраний":
                self.publisher.notify(c.master_id, "not_chosen", "Клієнт обрав іншого майстра",
                                      f"Заявка №{req.id} передана іншому майстру")
        self.publisher.notify(req.client_id, "status", "Майстра призначено",
                              f"Заявка №{req.id}: статус «{RequestStatus.MASTER_CHOSEN}»")

    # 10.5 — заявки без майстра понад 30 хв (викликає Планувальник фонових задач)
    def escalate_unassigned(self) -> int:
        moment = now() - timedelta(minutes=settings.unassigned_minutes)
        operators = self.users.list_users(Role.OPERATOR)
        count = 0
        for req in self.requests.unassigned_older_than(moment):
            if req.escalated_to_operator:
                continue
            req.escalated_to_operator = True
            self.audit.record(None, "escalated_to_operator", "request", req.id)
            for op in operators:
                self.publisher.notify(op.id, "unassigned", "Заявка без майстра",
                                      f"Заявку №{req.id} ніхто не прийняв за {settings.unassigned_minutes} хв")
            count += 1
        self.db.commit()
        return count

    def escalated(self) -> list[ServiceRequest]:
        return self.requests.escalated()

    def open_requests(self) -> list[ServiceRequest]:
        return [r for r in self.requests.all() if r.status in (RequestStatus.NEW, RequestStatus.HAS_CANDIDATES)]
