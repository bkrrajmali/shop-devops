"""A pretend payment provider. No real money or card details are involved."""
import os
import time
import uuid
from typing import Literal

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

import telemetry

app = FastAPI(title="payments")
log = telemetry.setup(app, "payments")

# The "Break it" page changes this. Set ALLOW_FAULTS=false anywhere the public can reach.
ALLOW_FAULTS = os.getenv("ALLOW_FAULTS", "false").lower() == "true"
state = {"mode": "normal"}


class Payment(BaseModel):
    order_id: int
    amount: int = Field(gt=0)


class Mode(BaseModel):
    mode: Literal["normal", "slow", "failing"]


@app.get("/ready")
def ready():
    return {"status": "ready"}


@app.get("/mode")
def get_mode():
    return {**state, "can_change": ALLOW_FAULTS}


@app.put("/mode")
def set_mode(new: Mode):
    if not ALLOW_FAULTS:
        raise HTTPException(403, "Faults are turned off here")
    state["mode"] = new.mode
    log.warning("mode changed", extra={"fields": {"mode": new.mode}})
    return {**state, "can_change": True}


@app.post("/payments", status_code=201)
def take_payment(p: Payment):
    if state["mode"] == "slow":
        time.sleep(3)
    if state["mode"] == "failing":
        log.error("payment provider down", extra={"fields": {"order_id": p.order_id}})
        raise HTTPException(503, "Payment provider is down")
    return {"payment_id": str(uuid.uuid4()), "order_id": p.order_id, "status": "paid"}
