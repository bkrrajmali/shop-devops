import os
from contextlib import asynccontextmanager

import httpx
from fastapi import FastAPI, HTTPException
from prometheus_client import Counter
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from psycopg_pool import ConnectionPool
from pydantic import BaseModel, Field

import telemetry

PRODUCTS_URL = os.getenv("PRODUCTS_URL", "http://products:8000")
PAYMENTS_URL = os.getenv("PAYMENTS_URL", "http://payments:8000")
ORDERS = Counter("shop_orders_total", "Orders placed", ["status"])

pool = ConnectionPool(os.getenv("DATABASE_URL", ""), open=False, kwargs={"row_factory": dict_row})
http = httpx.Client(timeout=8)


@asynccontextmanager
async def lifespan(_: FastAPI):
    pool.open(wait=True, timeout=30)
    with pool.connection() as db:
        db.execute("""CREATE TABLE IF NOT EXISTS orders (
            id SERIAL PRIMARY KEY, items JSONB NOT NULL, total INTEGER NOT NULL,
            status TEXT NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT now())""")
    yield
    pool.close()


app = FastAPI(title="orders", lifespan=lifespan)
log = telemetry.setup(app, "orders")

# Start these at zero, so the very first failed or slow order shows up as an increase.
ORDERS.labels("paid")
ORDERS.labels("failed")
telemetry.DURATION.labels("orders", "POST", "/orders")


class Item(BaseModel):
    product_id: int
    quantity: int = Field(ge=1, le=20)


class NewOrder(BaseModel):
    items: list[Item] = Field(min_length=1, max_length=20)


@app.get("/ready")
def ready():
    with pool.connection(timeout=2) as db:
        db.execute("SELECT 1")
    return {"status": "ready"}


def look_up(item: Item) -> dict:
    """Take the name and price from the products service, never from the browser."""
    try:
        r = http.get(f"{PRODUCTS_URL}/products/{item.product_id}")
    except httpx.HTTPError as e:
        log.error("products unreachable", extra={"fields": {"reason": repr(e)}})
        raise HTTPException(502, "Products service is not responding")
    if r.status_code == 404:
        raise HTTPException(400, f"Product {item.product_id} does not exist")
    if r.status_code != 200:
        raise HTTPException(502, "Products service returned an error")
    p = r.json()
    return {"product_id": p["id"], "name": p["name"], "price": p["price"],
            "color": p["color"], "quantity": item.quantity}


def pay(order_id: int, amount: int) -> bool:
    try:
        r = http.post(f"{PAYMENTS_URL}/payments", json={"order_id": order_id, "amount": amount})
        if r.status_code == 201:
            return True
        reason = f"status {r.status_code}"
    except httpx.HTTPError as e:
        reason = repr(e)
    log.error("payment failed", extra={"fields": {"order_id": order_id, "reason": reason}})
    return False


@app.post("/orders", status_code=201)
def place_order(order: NewOrder):
    items = [look_up(i) for i in order.items]
    total = sum(i["price"] * i["quantity"] for i in items)
    with pool.connection() as db:
        order_id = db.execute("INSERT INTO orders (items, total, status) VALUES (%s, %s, 'pending') RETURNING id",
                              (Jsonb(items), total)).fetchone()["id"]
    status = "paid" if pay(order_id, total) else "failed"
    with pool.connection() as db:
        saved = db.execute("UPDATE orders SET status = %s WHERE id = %s RETURNING *", (status, order_id)).fetchone()
    ORDERS.labels(status).inc()
    if status == "failed":
        raise HTTPException(502, f"Payment for order {order_id} did not go through")
    log.info("order paid", extra={"fields": {"order_id": order_id, "total": total}})
    return saved


@app.get("/orders")
def list_orders():
    with pool.connection() as db:
        return db.execute("SELECT * FROM orders ORDER BY id DESC LIMIT 30").fetchall()
