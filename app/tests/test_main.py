import pytest

from main import app


@pytest.fixture
def client():
    app.config["TESTING"] = True
    with app.test_client() as c:
        yield c


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.get_json() == {"status": "ok"}


def test_orders(client):
    r = client.get("/orders")
    assert r.status_code == 200
    body = r.get_json()
    assert "orders" in body
    assert len(body["orders"]) == 3
