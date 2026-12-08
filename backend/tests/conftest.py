import os
import sys
import pathlib

DB = pathlib.Path(__file__).parent / "test.db"
if DB.exists():
    DB.unlink()
os.environ["DATABASE_URL"] = f"sqlite:///{DB}"
os.environ["REDIS_URL"] = ""
os.environ["SERVICE_TOKEN"] = "svc"
sys.path.insert(0, str(pathlib.Path(__file__).parent.parent))

import pyotp  # noqa: E402
import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402
from app.seed import ADMIN_TOTP, OPERATOR_TOTP  # noqa: E402


@pytest.fixture(scope="session")
def client():
    with TestClient(app) as c:
        yield c


def login(c, email, password, totp=None):
    r = c.post("/api/auth/login", json={"email": email, "password": password,
                                        "totp_code": pyotp.TOTP(totp).now() if totp else None})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['token']}"}


@pytest.fixture(scope="session")
def h(client):
    return {
        "client": login(client, "client@test.ua", "client123"),
        "m1": login(client, "master1@test.ua", "master123"),
        "m2": login(client, "master2@test.ua", "master123"),
        "m3": login(client, "master3@test.ua", "master123"),
        "op": login(client, "operator@test.ua", "operator123", OPERATOR_TOTP),
        "admin": login(client, "admin@test.ua", "admin123", ADMIN_TOTP),
    }
