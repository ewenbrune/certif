#!/usr/bin/env bash
# Attack A — play the VICTIM. For this to feel real, the app must be up
# (run labs/03-ca-signed/deploy.sh first); the real app is served at
# 127.0.0.1:443 and the attacker forwards to it.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MITCA="${ROOT}/.runtime/mitm/mitmproxy-ca-cert.pem"

if [[ ! -f "$MITCA" ]]; then
  echo "[err] attacker not running. Run: attacks/04-https-mitm/run-attacker.sh"
  exit 1
fi

echo "================================================================"
echo " 1) Victim WITHOUT trusting the attacker CA  (should FAIL)"
echo "================================================================"
curl -sS --proxy http://127.0.0.1:8080 https://app.tls.local/ \
  || echo ">>> Connection REJECTED — the client refused the attacker's certificate."
echo

echo "================================================================"
echo " 2) Victim that BLINDLY TRUSTS the attacker CA  (MITM succeeds)"
echo "================================================================"
curl -sS --proxy http://127.0.0.1:8080 --cacert "$MITCA" https://app.tls.local/
echo
echo ">>> The page loaded, but look: the attacker injected a marker into it."
echo ">>> Check the attacker's live log for 'INTERCEPTED':"
echo "       docker logs -f mitm-lab"
