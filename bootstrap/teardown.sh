#!/usr/bin/env bash
# Destroys the cluster and removes all generated CA/cert artifacts.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER_NAME="tls-lab"

echo "[..] deleting kind cluster '${CLUSTER_NAME}'"
kind delete cluster --name "${CLUSTER_NAME}" || true

echo "[..] removing generated CA/cert/keys artifacts (.runtime/)"
rm -rf "${ROOT}/.runtime"

echo "[ok] teardown complete"
