#!/usr/bin/env bash
# Lab 03 — deploy the demo app behind a CA-SIGNED (trusted) certificate.
# The TLS Secret contains the fullchain (leaf + intermediate) so clients can
# rebuild the chain back to the Root CA.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LEAF="${ROOT}/.runtime/leaf/app.tls.local"

bash "${ROOT}/labs/03-ca-signed/generate-cert.sh"
kubectl apply -f "${ROOT}/shared/demo-app/deploy.yaml"

# Create/replace the TLS Secret using the fullchain + key.
kubectl create secret tls app-tls \
  --cert="${LEAF}/fullchain.pem" \
  --key="${LEAF}/key.pem" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -f "${ROOT}/labs/03-ca-signed/ingress.yaml"
kubectl rollout status deployment/demo-app --timeout=120s

echo
echo "[ok] Lab 03 deployed: HTTPS with a CA-SIGNED certificate."
echo
echo "  Untrusted client (no CA installed) -> still fails:"
echo "    curl --noproxy '*' --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/"
echo
echo "  Client that TRUSTS the lab Root CA -> succeeds with no warning:"
echo "    curl --noproxy '*' --cacert ${ROOT}/.runtime/ca/trust.pem --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/"
echo
echo "  Inspect the full chain served by nginx:"
echo "    echo | openssl s_client -connect 127.0.0.1:443 -servername app.tls.local 2>/dev/null | grep -A1 'Certificate chain'"
