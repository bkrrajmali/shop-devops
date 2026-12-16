import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from pydantic import BaseModel, Field

import telemetry

pool = ConnectionPool(os.getenv("DATABASE_URL", ""), open=False, kwargs={"row_factory": dict_row})

# name, where it's from, taste, price in paise, colour, tin pattern
SEED = [
    ("Darjeeling First Flush", "Kurseong, West Bengal", "Muscatel grape, spring flowers", 64000, "#d9bd2b", "peaks"),
    ("Assam Breakfast", "Jorhat, Assam", "Malt, dark honey, takes milk well", 32000, "#b23a1e", "stripes"),
    ("Nilgiri Frost", "Coonoor, Tamil Nadu", "Orange peel, clean and bright", 41000, "#ec8a2f", "rings"),
    ("Kangra Green", "Palampur, Himachal", "Fresh peas, toasted almond", 38000, "#6f9e3f", "leaves"),
    ("Kashmiri Kahwa", "Blended in Srinagar", "Saffron, cardamom, almond", 56000, "#e0a100", "stars"),
    ("Masala Chai", "Blended in Pune", "Ginger, clove, black pepper", 29000, "#8a4527", "dots"),
    ("Rose White", "Sikkim and Pushkar", "Rose petal, melon, very light", 72000, "#e07f8c", "petals"),
    ("Tulsi Evening", "Uttarakhand", "Holy basil, mint, no caffeine", 26000, "#6b5596", "waves"),
]


@asynccontextmanager
async def lifespan(_: FastAPI):
    pool.open(wait=True, timeout=30)
    with pool.connection() as db:
        db.execute("""CREATE TABLE IF NOT EXISTS products (
            id SERIAL PRIMARY KEY, name TEXT UNIQUE NOT NULL, origin TEXT NOT NULL,
            taste TEXT NOT NULL, price INTEGER NOT NULL, color TEXT NOT NULL, pattern TEXT NOT NULL)""")
        for row in SEED:
            db.execute("""INSERT INTO products (name, origin, taste, price, color, pattern)
                VALUES (%s, %s, %s, %s, %s, %s) ON CONFLICT (name) DO NOTHING""", row)
    yield
    pool.close()


app = FastAPI(title="products", lifespan=lifespan)
log = telemetry.setup(app, "products")


class NewProduct(BaseModel):
    name: str = Field(min_length=1, max_length=80)
    origin: str = Field(max_length=80)
    taste: str = Field(max_length=120)
    price: int = Field(gt=0, description="Price in paise: 64000 is ₹640")
    color: str = Field(default="#6f9e3f", pattern="^#[0-9a-fA-F]{6}$")
    pattern: str = Field(default="stripes", max_length=20)


@app.get("/ready")
def ready():
    with pool.connection(timeout=2) as db:
        db.execute("SELECT 1")
    return {"status": "ready"}


@app.get("/products")
def list_products():
    with pool.connection() as db:
        return db.execute("SELECT * FROM products ORDER BY id").fetchall()


@app.get("/products/{product_id}")
def get_product(product_id: int):
    with pool.connection() as db:
        product = db.execute("SELECT * FROM products WHERE id = %s", (product_id,)).fetchone()
    if not product:
        raise HTTPException(404, "No such product")
    return product


@app.post("/products", status_code=201)
def add_product(p: NewProduct):
    with pool.connection() as db:
        product = db.execute("""INSERT INTO products (name, origin, taste, price, color, pattern)
            VALUES (%s, %s, %s, %s, %s, %s) ON CONFLICT (name) DO NOTHING RETURNING *""",
            (p.name, p.origin, p.taste, p.price, p.color, p.pattern)).fetchone()
    if not product:
        raise HTTPException(409, "A product with that name already exists")
    return product
