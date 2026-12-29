#!/usr/bin/env bash
# Creates the whole local platform: cluster, monitoring, application.
set -euo pipefail
cd "$(dirname "$0")/.."

for tool in docker kind kubectl helm terraform openssl curl; do
  command -v "$tool" >/dev/null || { echo "Missing tool: $tool" >&2; exit 1; }
done

terraform -chdir=terraform/local init -input=false
terraform -chdir=terraform/local apply -input=false -auto-approve

scripts/deploy.sh
scripts/smoke-test.sh

cat <<EOF

PulseCheck  http://localhost:8088/api/v1/status
Grafana     http://localhost:3030/d/pulsecheck

To use kubectl:  export KUBECONFIG="$PWD/terraform/local/kubeconfig"
EOF
