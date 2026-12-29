#!/usr/bin/env bash
# Deletes the local cluster and everything in it.
set -euo pipefail
cd "$(dirname "$0")/.."
terraform -chdir=terraform/local destroy -input=false -auto-approve
