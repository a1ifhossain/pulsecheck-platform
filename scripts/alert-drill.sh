#!/usr/bin/env bash
# Breaks the demo site, waits for the alert, repairs it, waits for the all-clear.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
source scripts/lib.sh

# Stops Git Bash on Windows from rewriting the API path into a file path
export MSYS2_ARG_CONV_EXCL="/api"

# ALERTS{alertname="PulseCheckTargetDown",target="demo-site",alertstate="firing"}
query='ALERTS%7Balertname%3D%22PulseCheckTargetDown%22%2Ctarget%3D%22demo-site%22%2Calertstate%3D%22firing%22%7D'
path="/api/v1/namespaces/monitoring/services/prometheus-operated:9090/proxy/api/v1/query?query=$query"

# Prints firing or quiet. Prints unknown if Prometheus does not answer, so that
# a broken monitoring stack can never pass as good news.
alert_state() {
  local answer
  answer="$(kubectl get --raw "$path" 2>/dev/null)" || answer=""
  case "$answer" in
    *'"result":[]'*) echo quiet ;;
    *'"alertname":"PulseCheckTargetDown"'*) echo firing ;;
    *) echo unknown ;;
  esac
}

wait_for() {
  local wanted="$1" limit="$2" started=$SECONDS
  until [[ "$(alert_state)" == "$wanted" ]]; do
    if ((SECONDS - started > limit)); then
      echo "FAIL  alert is $(alert_state) after ${limit}s, expected $wanted" >&2
      exit 1
    fi
    sleep 2
  done
  echo "PASS  alert is $wanted after $((SECONDS - started))s"
}

if [[ "$(alert_state)" != quiet ]]; then
  echo "The alert must be quiet before the drill, but it is $(alert_state)." >&2
  exit 1
fi

trap 'kubectl -n pulsecheck scale deployment/demo-site --replicas=1 >/dev/null' EXIT

echo "Stopping demo-site..."
kubectl -n pulsecheck scale deployment/demo-site --replicas=0 >/dev/null
wait_for firing 240

echo "Starting demo-site again..."
kubectl -n pulsecheck scale deployment/demo-site --replicas=1 >/dev/null
wait_for quiet 180
