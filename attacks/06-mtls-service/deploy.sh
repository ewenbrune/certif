#!/usr/bin/env bash
# Attack C — deploy the mTLS server + client pods.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

bash "${ROOT}/attacks/06-mtls-service/generate-certs.sh"
kubectl apply -f "${ROOT}/attacks/06-mtls-service/deploy.yaml"
kubectl rollout status deployment/mtls-server --timeout=120s
kubectl rollout status deployment/mtls-client --timeout=120s

echo
echo "[ok] mTLS lab deployed."
echo "Now prove impersonation fails:"
echo "  bash attacks/06-mtls-service/run-client.sh"
