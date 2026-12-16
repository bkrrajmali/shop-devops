import pytest
from fastapi.testclient import TestClient

import main

client = TestClient(main.app)
PAYMENT = {"order_id": 1, "amount": 100}


@pytest.fixture(autouse=True)
def reset(monkeypatch):
    monkeypatch.setattr(main, "ALLOW_FAULTS", True)
    main.state["mode"] = "normal"


def test_payment_works():
    assert client.post("/payments", json=PAYMENT).status_code == 201


def test_failing_mode():
    client.put("/mode", json={"mode": "failing"})
    assert client.post("/payments", json=PAYMENT).status_code == 503


def test_faults_can_be_turned_off(monkeypatch):
    monkeypatch.setattr(main, "ALLOW_FAULTS", False)
    assert client.put("/mode", json={"mode": "failing"}).status_code == 403
    assert client.post("/payments", json=PAYMENT).status_code == 201
