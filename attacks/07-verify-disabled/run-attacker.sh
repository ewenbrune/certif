#!/usr/bin/env bash
# Attack D — start the ATTACKER: a mitmproxy in the middle of app.tls.local.
# Same attacker as Lab 04, reused so this lab can focus on the CLIENT side.
#   - listens on 127.0.0.1:8080
#   - forges a cert for app.tls.local, forwards to the real app
#   - addon logs every decrypted request and injects a visible PWNED marker
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MITER="${ROOT}/.runtime/mitm"
mkdir -p "${MITER}"

docker rm -f mitm-verify 2>/dev/null || true

echo "[..] starting attacker (mitmproxy) on 127.0.0.1:8080"
docker run -d --name mitm-verify --rm \
  --entrypoint mitmdump \
  -p 8080:8080 \
  --add-host app.tls.local:host-gateway \
  -v "${MITER}:/home/mitmproxy/.mitmproxy" \
  -v "${ROOT}/attacks/04-https-mitm/mitm-addon.py:/opt/addon.py:ro" \
  mitmproxy/mitmproxy \
  -s /opt/addon.py -w /home/mitmproxy/.mitmproxy/flows \
  --set confdir=/home/mitmproxy/.mitmproxy --ssl-insecure

echo "[..] waiting for the attacker CA to be generated"
for _ in $(seq 1 30); do
  [[ -f "${MITER}/mitmproxy-ca-cert.pem" ]] && break
  sleep 1
done

if [[ -f "${MITER}/mitmproxy-ca-cert.pem" ]]; then
  echo "[ok] attacker running on :8080. Live log: docker logs -f mitm-verify"
else
  echo "[warn] attacker CA not found yet; check: docker logs mitm-verify"
fi
