import time

import httpx
import pytest
from fastapi.testclient import TestClient

from pulsecheck.config import Config
from pulsecheck.main import create_app


def fake_internet(request: httpx.Request) -> httpx.Response:
    """Stands in for real websites so tests never touch the network."""
    if request.url.host == "good.test":
        return httpx.Response(200)
    if request.url.host == "broken.test":
        return httpx.Response(500)
    raise httpx.ConnectError("connection refused", request=request)


@pytest.fixture
def config() -> Config:
    return Config.model_validate(
        {
            "interval_seconds": 60,
            "targets": [
                {"name": "good", "url": "http://good.test"},
                {"name": "broken", "url": "http://broken.test"},
                {"name": "offline", "url": "http://offline.test"},
            ],
        }
    )


@pytest.fixture
def client(config):
    app = create_app(config, "test-token", httpx.MockTransport(fake_internet))
    with TestClient(app) as test_client:
        deadline = time.time() + 5
        while test_client.get("/readyz").status_code != 200:
            assert time.time() < deadline, "app never became ready"
            time.sleep(0.01)
        yield test_client
