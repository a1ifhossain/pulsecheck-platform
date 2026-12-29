"""Checks every target on a schedule and keeps the latest result."""

import asyncio
import logging
import time
from dataclasses import asdict, dataclass

import httpx
from prometheus_client import CollectorRegistry, Counter, Gauge, Histogram

from .config import Config, Target

log = logging.getLogger("pulsecheck")


@dataclass
class Result:
    name: str
    url: str
    up: bool
    status_code: int | None
    duration_seconds: float
    error: str | None
    checked_at: float


class Monitor:
    def __init__(self, config: Config, client: httpx.AsyncClient) -> None:
        self.config = config
        self.client = client
        self.results: dict[str, Result] = {}
        self.started_at = time.time()
        self.last_run: float | None = None

        # A registry per monitor keeps metrics separate between tests.
        self.registry = CollectorRegistry()
        self.up = Gauge(
            "pulsecheck_target_up",
            "1 if the last check of the target succeeded, otherwise 0",
            ["target"],
            registry=self.registry,
        )
        self.checks = Counter(
            "pulsecheck_checks_total",
            "Number of checks by result",
            ["target", "result"],
            registry=self.registry,
        )
        self.duration = Histogram(
            "pulsecheck_check_duration_seconds",
            "Time taken by a check",
            ["target"],
            registry=self.registry,
        )

    async def check(self, target: Target) -> Result:
        started = time.perf_counter()
        status_code, error = None, None
        try:
            response = await self.client.get(str(target.url), timeout=target.timeout_seconds)
            status_code = response.status_code
            if status_code != target.expected_status:
                error = f"expected {target.expected_status}, got {status_code}"
        except httpx.HTTPError as exc:
            error = type(exc).__name__

        result = Result(
            name=target.name,
            url=str(target.url),
            up=error is None,
            status_code=status_code,
            duration_seconds=round(time.perf_counter() - started, 4),
            error=error,
            checked_at=time.time(),
        )
        self._record(result)
        return result

    def _record(self, result: Result) -> None:
        previous = self.results.get(result.name)
        self.results[result.name] = result
        self.up.labels(result.name).set(1 if result.up else 0)
        self.checks.labels(result.name, "success" if result.up else "failure").inc()
        self.duration.labels(result.name).observe(result.duration_seconds)

        # Log state changes only, so an outage does not flood the logs.
        if previous is None or previous.up != result.up:
            level = logging.INFO if result.up else logging.WARNING
            state = "up" if result.up else "down"
            log.log(level, "target=%s state=%s error=%s", result.name, state, result.error)

    async def run_once(self) -> list[Result]:
        results = await asyncio.gather(*(self.check(t) for t in self.config.targets))
        self.last_run = time.time()
        return results

    async def run_forever(self) -> None:
        while True:
            try:
                await self.run_once()
            except Exception:
                log.exception("check round failed")
            await asyncio.sleep(self.config.interval_seconds)

    @property
    def ready(self) -> bool:
        """True once every target has been checked at least once."""
        return self.last_run is not None

    @property
    def stalled(self) -> bool:
        """True if the check loop has stopped making progress."""
        slowest = max(target.timeout_seconds for target in self.config.targets)
        allowed = 3 * (self.config.interval_seconds + slowest)
        return time.time() - (self.last_run or self.started_at) > allowed

    def status(self) -> dict:
        results = [asdict(result) for result in self.results.values()]
        return {"healthy": all(r["up"] for r in results), "targets": results}
