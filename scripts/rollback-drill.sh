#!/usr/bin/env bash
# Ships a release that cannot start, and proves that users never notice.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
source scripts/lib.sh

url="${1:-http://localhost:8088}"
stop_file="$(mktemp)"
log="$(mktemp)"

# Call the API without a break while the bad release goes out
(
  while [[ -e "$stop_file" ]]; do
    curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 "$url/api/v1/status" || true
    sleep 0.2
  done
) >"$log" &
poller=$!

echo "Releasing an image tag that does not exist..."
if helm upgrade pulsecheck charts/pulsecheck --namespace pulsecheck \
  --values charts/pulsecheck/values-local.yaml --set image.tag=does-not-exist \
  --rollback-on-failure --timeout 45s >/dev/null 2>&1; then
  released=true
else
  released=false
fi

rm -f "$stop_file"
wait "$poller"
total="$(wc -l <"$log" | tr -d ' ')"
good="$(grep -c '^200$' "$log" || true)"
rm -f "$log"

helm history pulsecheck --namespace pulsecheck --max 3
echo "Requests during the bad release: $total, successful: $good"

if [[ "$released" == true ]]; then
  echo "FAIL  Helm accepted the broken release"
  exit 1
fi
if [[ "$total" -eq 0 || "$total" -ne "$good" ]]; then
  echo "FAIL  some requests were lost"
  exit 1
fi
echo "PASS  Helm rolled back and no request failed"
