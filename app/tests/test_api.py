import time


def by_name(client) -> dict:
    return {t["name"]: t for t in client.get("/api/v1/status").json()["targets"]}


def test_healthy_target_is_up(client):
    target = by_name(client)["good"]
    assert target["up"] is True
    assert target["status_code"] == 200


def test_wrong_status_code_is_down(client):
    target = by_name(client)["broken"]
    assert target["up"] is False
    assert target["error"] == "expected 200, got 500"


def test_connection_error_is_down(client):
    target = by_name(client)["offline"]
    assert target["up"] is False
    assert target["status_code"] is None
    assert target["error"] == "ConnectError"


def test_overall_status_is_unhealthy_when_one_target_is_down(client):
    assert client.get("/api/v1/status").json()["healthy"] is False


def test_metrics_show_state_per_target(client):
    body = client.get("/metrics").text
    assert 'pulsecheck_target_up{target="good"} 1.0' in body
    assert 'pulsecheck_target_up{target="broken"} 0.0' in body


def test_manual_run_needs_the_token(client):
    url = "/api/v1/checks/run"
    assert client.post(url).status_code == 401
    assert client.post(url, headers={"Authorization": "Bearer wrong"}).status_code == 401


def test_manual_run_checks_again(client):
    before = client.app.state.monitor.last_run
    response = client.post("/api/v1/checks/run", headers={"Authorization": "Bearer test-token"})
    assert response.status_code == 200
    assert client.app.state.monitor.last_run >= before
    assert 'pulsecheck_checks_total{result="success",target="good"} 2.0' in (
        client.get("/metrics").text
    )


def test_liveness_fails_when_the_loop_stalls(client):
    assert client.get("/healthz").status_code == 200
    client.app.state.monitor.last_run = time.time() - 3600
    assert client.get("/healthz").status_code == 503


def test_liveness_ignores_targets_being_down(client):
    """A broken website must never cause our own pods to restart."""
    assert by_name(client)["broken"]["up"] is False
    assert client.get("/healthz").status_code == 200
