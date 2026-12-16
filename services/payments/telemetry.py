"""Logs, metrics and traces. The same file is used by every service."""
import json
import logging
import os
import sys
import time

from fastapi import FastAPI, Request
from fastapi.responses import Response
from opentelemetry import trace
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

REQUESTS = Counter("http_requests_total", "HTTP requests", ["service", "method", "path", "status"])
DURATION = Histogram("http_request_duration_seconds", "HTTP request time", ["service", "method", "path"])
QUIET = {"/health", "/ready", "/metrics"}


class JsonFormatter(logging.Formatter):
    def __init__(self, service: str):
        super().__init__()
        self.service = service

    def format(self, record: logging.LogRecord) -> str:
        line = {
            "time": self.formatTime(record, "%Y-%m-%dT%H:%M:%S%z"),
            "level": record.levelname.lower(),
            "service": self.service,
            "message": record.getMessage(),
            **getattr(record, "fields", {}),
        }
        span = trace.get_current_span().get_span_context()
        if span.is_valid:
            line["trace_id"] = f"{span.trace_id:032x}"
        if record.exc_info:
            line["error"] = self.formatException(record.exc_info)
        return json.dumps(line)


def setup_tracing(app: FastAPI, service: str) -> None:
    """Send a trace of every request to Alloy. Does nothing when no address is set, as in tests."""
    if not os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT"):
        return
    from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
    from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
    from opentelemetry.sdk.resources import Resource
    from opentelemetry.sdk.trace import TracerProvider
    from opentelemetry.sdk.trace.export import BatchSpanProcessor

    provider = TracerProvider(resource=Resource.create({"service.name": service}))
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter(), schedule_delay_millis=1000))
    trace.set_tracer_provider(provider)
    FastAPIInstrumentor.instrument_app(app, excluded_urls="health,ready,metrics", exclude_spans=["receive", "send"])
    # Calls to other services and to the database, where a service has them.
    try:
        from opentelemetry.instrumentation.httpx import HTTPXClientInstrumentor
        HTTPXClientInstrumentor().instrument()
    except ImportError:
        pass
    try:
        from opentelemetry.instrumentation.psycopg import PsycopgInstrumentor
        PsycopgInstrumentor().instrument()
    except ImportError:
        pass


def setup(app: FastAPI, service: str) -> logging.Logger:
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter(service))
    log = logging.getLogger(service)
    log.handlers = [handler]
    log.setLevel(logging.INFO)
    log.propagate = False
    setup_tracing(app, service)

    @app.middleware("http")
    async def record(request: Request, call_next):
        start = time.perf_counter()
        status = 500
        try:
            response = await call_next(request)
            status = response.status_code
            return response
        except Exception:
            log.exception("unhandled error")
            raise
        finally:
            # Use the route pattern, not the real URL, to keep the number of metrics small.
            path = getattr(request.scope.get("route"), "path", "unmatched")
            seconds = time.perf_counter() - start
            if path not in QUIET:
                REQUESTS.labels(service, request.method, path, status).inc()
                DURATION.labels(service, request.method, path).observe(seconds)
                log.info("request", extra={"fields": {
                    "method": request.method, "path": path,
                    "status": status, "ms": round(seconds * 1000, 1)}})

    @app.get("/health")
    def health():
        return {"status": "ok"}

    @app.get("/metrics")
    def metrics():
        return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)

    return log
