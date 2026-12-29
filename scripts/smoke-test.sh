#!/usr/bin/env bash
# Checks a running PulseCheck from the outside, the way a user would.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
source scripts/lib.sh

url="${1:-http://localhost:8088}"
token="$(kubectl -n pulsecheck get secret pulsecheck-admin -o jsonpath='{.data.token}' | base64 -d)"
failed=0

check() {
  local name="$1" expected="$2"
  shift 2
  local actual
  actual="$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$@" || true)"
  if [[ "$actual" == "$expected" ]]; then
    echo "PASS  $name ($actual)"
  else
    echo "FAIL  $name: expected $expected, got $actual"
    failed=1
  fi
}

check "liveness" 200 "$url/healthz"
check "readiness" 200 "$url/readyz"
check "status API" 200 "$url/api/v1/status"
check "metrics" 200 "$url/metrics"
check "manual run without a token is refused" 401 -X POST "$url/api/v1/checks/run"
check "manual run with the token works" 200 -X POST \
  -H "Authorization: Bearer $token" "$url/api/v1/checks/run"

if curl -s --max-time 15 "$url/metrics" | grep -q '^pulsecheck_target_up{target="self"} 1.0'; then
  echo "PASS  the service can reach itself through cluster DNS"
else
  echo "FAIL  the service cannot reach itself through cluster DNS"
  failed=1
fi

exit "$failed"
