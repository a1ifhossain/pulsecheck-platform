# Shared by the other scripts. Points kubectl at the kind cluster and nothing else.
# shellcheck shell=bash

export CLUSTER_NAME="${CLUSTER_NAME:-pulsecheck}"

if [[ -f terraform/local/kubeconfig ]]; then
  export KUBECONFIG="$PWD/terraform/local/kubeconfig"
fi

context="$(kubectl config current-context 2>/dev/null || true)"
if [[ "$context" != "kind-$CLUSTER_NAME" ]]; then
  echo "kubectl points at '${context:-nothing}', expected 'kind-$CLUSTER_NAME'." >&2
  echo "Run scripts/up.sh first." >&2
  exit 1
fi
