#!/usr/bin/env bash
# Builds the image, loads it into the kind cluster and installs the chart.
# Extra arguments go to Helm, for example: scripts/deploy.sh --set replicaCount=3
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
source scripts/lib.sh

if [[ "${SKIP_BUILD:-}" != "true" ]]; then
  docker build -t pulsecheck:local app
fi
kind load docker-image pulsecheck:local --name "$CLUSTER_NAME"

kubectl create namespace pulsecheck --dry-run=client -o yaml | kubectl apply -f -

# Create the admin token once, straight in the cluster, so it never touches a file
if ! kubectl -n pulsecheck get secret pulsecheck-admin >/dev/null 2>&1; then
  kubectl -n pulsecheck create secret generic pulsecheck-admin \
    --from-literal=token="$(openssl rand -hex 24)"
fi

kubectl apply -f scripts/demo-site.yaml
kubectl -n pulsecheck rollout status deployment/demo-site --timeout=90s

helm upgrade --install pulsecheck charts/pulsecheck \
  --namespace pulsecheck \
  --values charts/pulsecheck/values-local.yaml \
  --set-string podAnnotations.image="$(docker image inspect --format '{{.Id}}' pulsecheck:local)" \
  --rollback-on-failure --timeout 3m "$@"
