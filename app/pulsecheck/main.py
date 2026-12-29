"""HTTP API for PulseCheck."""

import asyncio
import hmac
import logging
import os
from contextlib import asynccontextmanager, suppress
from typing import Annotated

import httpx
from fastapi import FastAPI, Header, HTTPException, Response
from prometheus_client import CONTENT_TYPE_LATEST, generate_latest

from . import __version__
from .config import Config, load_config
from .monitor import Monitor

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
logging.getLogger("httpx").setLevel(logging.WARNING)


class HideProbes(logging.Filter):
    """Drops access logs for probes and scrapes, which arrive every few seconds."""

    def filter(self, record: logging.LogRecord) -> bool:
        message = record.getMessage()
        return not any(path in message for path in ("/healthz", "/readyz", "/metrics"))


def create_app(
    config: Config | None = None,
    admin_token: str | None = None,
    transport: httpx.AsyncBaseTransport | None = None,
) -> FastAPI:
    config = config or load_config(os.getenv("PULSECHECK_CONFIG", "targets.yaml"))
    admin_token = admin_token or os.getenv("PULSECHECK_ADMIN_TOKEN")

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        logging.getLogger("uvicorn.access").addFilter(HideProbes())
        headers = {"User-Agent": f"pulsecheck/{__version__}"}
        async with httpx.AsyncClient(headers=headers, transport=transport) as client:
            app.state.monitor = Monitor(config, client)
            loop = asyncio.create_task(app.state.monitor.run_forever())
            yield
            loop.cancel()
            with suppress(asyncio.CancelledError):
                await loop

    app = FastAPI(title="PulseCheck", version=__version__, lifespan=lifespan)

    @app.get("/")
    def index() -> dict:
        return {"service": "pulsecheck", "version": __version__, "docs": "/docs"}

    @app.get("/api/v1/status")
    def status() -> dict:
        return app.state.monitor.status()

    @app.post("/api/v1/checks/run")
    async def run_checks(authorization: Annotated[str, Header()] = "") -> dict:
        if not admin_token:
            raise HTTPException(503, "admin token is not configured")
        expected = f"Bearer {admin_token}"
        if not hmac.compare_digest(authorization.encode(), expected.encode()):
            raise HTTPException(401, "invalid token")
        await app.state.monitor.run_once()
        return app.state.monitor.status()

    @app.get("/healthz")
    def healthz() -> dict:
        if app.state.monitor.stalled:
            raise HTTPException(503, "check loop has stalled")
        return {"status": "ok"}

    @app.get("/readyz")
    def readyz() -> dict:
        if not app.state.monitor.ready:
            raise HTTPException(503, "first check round is still running")
        return {"status": "ready"}

    @app.get("/metrics")
    def metrics() -> Response:
        return Response(
            generate_latest(app.state.monitor.registry),
            media_type=CONTENT_TYPE_LATEST,
        )

    return app
