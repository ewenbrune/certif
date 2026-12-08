#!/usr/bin/env bash
# Lab 02 — deploy the demo app behind a SELF-SIGNED certificate.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

bash "${ROOT}/labs/02-self-signed/generate-cert.sh"
kubectl apply -f "${ROOT}/shared/demo-app/deploy.yaml"

# Create/replace the TLS Secret from the generated self-signed cert.
kubectl create secret tls app-tls \
  --cert="${ROOT}/.runtime/lab02/tls.crt" \
  --key="${ROOT}/.runtime/lab02/tls.key" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -f "${ROOT}/labs/02-self-signed/ingress.yaml"
kubectl rollout status deployment/demo-app --timeout=120s

echo
echo "[ok] Lab 02 deployed: HTTPS with a SELF-SIGNED certificate."
echo
echo "  The connection is encrypted BUT the certificate is NOT trusted:"
echo "    curl --noproxy '*' -v --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/"
echo "    # expect: 'self-signed certificate' / 'unable to get local issuer certificate'"
echo
echo "  Confirm with -k (insecure) to see it is still TLS:"
echo "    curl --noproxy '*' -vk --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/"
echo
echo "  Inspect the served cert:"
echo "    echo | openssl s_client -connect 127.0.0.1:443 -servername app.tls.local 2>/dev/null | openssl x509 -noout -subject -issuer"
