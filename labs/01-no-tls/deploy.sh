#!/usr/bin/env bash
# Lab 01 — deploy the demo app over plain HTTP (NO TLS).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

kubectl apply -f "${ROOT}/shared/demo-app/deploy.yaml"
kubectl apply -f "${ROOT}/labs/01-no-tls/ingress.yaml"
kubectl rollout status deployment/demo-app --timeout=120s

echo
echo "[ok] Lab 01 deployed: plain HTTP, NO certificate."
echo
echo "  Test it:"
echo "    curl --noproxy '*' -v --resolve app.tls.local:80:127.0.0.1 http://app.tls.local/"
echo
echo "  Observe the plaintext on the wire:"
echo "    sudo tcpdump -i any -A port 80  # then re-run the curl above"
