from fastapi.testclient import TestClient

import main

client = TestClient(main.app)  # no "with", so the database is never opened


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_metrics_are_exposed():
    assert "http_requests_total" in client.get("/metrics").text


def test_rejects_a_free_product():
    r = client.post("/products", json={"name": "x", "origin": "y", "taste": "z", "price": 0})
    assert r.status_code == 422


def test_starting_products_are_valid():
    for name, origin, taste, price, color, pattern in main.SEED:
        main.NewProduct(name=name, origin=origin, taste=taste, price=price, color=color, pattern=pattern)
