#!/usr/bin/env bash
# Creates the kind cluster and installs ingress-nginx.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER_NAME="tls-lab"

if kind get clusters 2>/dev/null | grep -q "^${CLUSTER_NAME}$"; then
  echo "[ok] cluster '${CLUSTER_NAME}' already exists"
else
  echo "[..] creating kind cluster '${CLUSTER_NAME}'"
  kind create cluster --name "${CLUSTER_NAME}" \
    --config "${ROOT}/bootstrap/kind-config.yaml"
fi

echo "[..] installing ingress-nginx (kind provider manifest)"
kubectl apply -f \
  https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

echo "[..] waiting for the ingress-nginx controller to be ready (up to 300s)"
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=300s

echo
echo "[ok] cluster '${CLUSTER_NAME}' is ready."
echo "You should now be able to reach an HTTP app at:"
echo "  curl --noproxy '*' --resolve app.tls.local:80:127.0.0.1 http://app.tls.local/"
