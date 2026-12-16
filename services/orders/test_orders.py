import httpx
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

import main

client = TestClient(main.app)
TEA = {"id": 1, "name": "Assam", "price": 32000, "color": "#b23a1e"}


def fake(monkeypatch, handler):
    monkeypatch.setattr(main, "http", httpx.Client(transport=httpx.MockTransport(handler)))


def test_rejects_an_empty_order():
    assert client.post("/orders", json={"items": []}).status_code == 422


def test_rejects_zero_quantity():
    assert client.post("/orders", json={"items": [{"product_id": 1, "quantity": 0}]}).status_code == 422


def test_price_comes_from_products(monkeypatch):
    fake(monkeypatch, lambda r: httpx.Response(200, json=TEA))
    assert main.look_up(main.Item(product_id=1, quantity=2))["price"] == 32000


def test_unknown_product(monkeypatch):
    fake(monkeypatch, lambda r: httpx.Response(404))
    with pytest.raises(HTTPException) as e:
        main.look_up(main.Item(product_id=99, quantity=1))
    assert e.value.status_code == 400


@pytest.mark.parametrize("status, paid", [(201, True), (503, False)])
def test_payment_result(monkeypatch, status, paid):
    fake(monkeypatch, lambda r: httpx.Response(status))
    assert main.pay(1, 100) is paid


def test_payments_unreachable(monkeypatch):
    def down(request):
        raise httpx.ConnectError("down")
    fake(monkeypatch, down)
    assert main.pay(1, 100) is False
