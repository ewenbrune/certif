#!/usr/bin/env bash
# Attack D — three different CLIENT behaviours against the same attacker.
# Requires the attacker to be running (run-attacker.sh) and a real app to be up
# (labs/03-ca-signed/deploy.sh).
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

if [[ ! -f "${ROOT}/.runtime/mitm/mitmproxy-ca-cert.pem" ]]; then
  echo "[err] attacker not running. Run: attacks/07-verify-disabled/run-attacker.sh"
  exit 1
fi

echo "===================================================================="
echo " 1) WELL-BEHAVED client  (verification ON, no rogue CA installed)"
echo "===================================================================="
if curl -sS --proxy http://127.0.0.1:8080 https://app.tls.local/ >/dev/null 2>&1; then
  echo ">>> UNEXPECTED: it went through (a well-behaved client should be rejected)"
else
  echo ">>> REJECTED: 'unable to get local issuer certificate'  (correct behaviour)"
fi
echo

echo "===================================================================="
echo " 2) 'INSECURE APP' via curl -k  (verification OFF)"
echo "===================================================================="
OUT="$(curl -sk --proxy http://127.0.0.1:8080 https://app.tls.local/ 2>/dev/null || true)"
if echo "$OUT" | grep -q "PWNED-BY-MITM"; then
  echo ">>> CONNECTED + page carries the PWNED marker -> attacker read it, NO CA installed"
else
  echo ">>> (marker not found — is the addon (from Lab 04) mounted and the app up?)"
fi
echo

echo "===================================================================="
echo " 3) 'INSECURE APP' via Python stdlib  (verify=False equivalent)"
echo "===================================================================="
python3 "${ROOT}/attacks/07-verify-disabled/insecure-client.py"
echo

echo ">>> Check the attacker log for the decrypted requests:"
echo "       docker logs -f mitm-verify"
