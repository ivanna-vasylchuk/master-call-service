"""Перевірка АЗВ-1 (відповідь < 500 мс). Запуск:
    locust -f loadtest/locustfile.py --host https://<адреса-api> --users 50 --spawn-rate 10 --run-time 1m --headless
"""
from locust import HttpUser, between, task


class Client(HttpUser):
    wait_time = between(0.5, 1.5)

    def on_start(self):
        r = self.client.post("/api/auth/login", json={"email": "client@test.ua", "password": "client123"})
        self.headers = {"Authorization": f"Bearer {r.json()['token']}"}

    @task(3)
    def catalog(self):
        self.client.get("/api/requests/catalog")

    @task(2)
    def my_requests(self):
        self.client.get("/api/requests", headers=self.headers)

    @task(1)
    def notifications(self):
        self.client.get("/api/auth/me/notifications", headers=self.headers)
