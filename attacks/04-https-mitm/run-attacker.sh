#!/usr/bin/env bash
# Attack A — start the ATTACKER: a mitmproxy in the middle of the victim's
# HTTPS traffic. mitmproxy generates its own CA and issues a certificate for
# app.tls.local signed by that (rogue) CA.
#   - listens on 127.0.0.1:8080 as a proxy
#   - forwards HTTPS to the REAL app (reached through the docker host gateway)
#   - writes its CA to .runtime/mitm/mitmproxy-ca-cert.pem
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MITER="${ROOT}/.runtime/mitm"
mkdir -p "${MITER}"

docker rm -f mitm-lab 2>/dev/null || true

echo "[..] starting attacker (mitmproxy) on 127.0.0.1:8080"
docker run -d --name mitm-lab --rm \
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
  echo "[ok] attacker running."
  echo "  attacker CA : ${MITER}/mitmproxy-ca-cert.pem"
  echo "  live log    : docker logs -f mitm-lab"
else
  echo "[warn] attacker CA not found yet; check: docker logs mitm-lab"
fi
