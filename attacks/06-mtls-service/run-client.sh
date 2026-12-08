#!/usr/bin/env bash
# Attack C — from the client pod, try to reach the mTLS-protected server with:
#   1) a valid client cert      -> granted
#   2) no client cert           -> denied
#   3) a forged/self-signed cert-> denied
set -euo pipefail

SERVER="https://mtls-server:8443/"
POD="$(kubectl get pod -l app=mtls-client -o jsonpath='{.items[0].metadata.name}')"

echo "=============================================================="
echo " 1) VALID client certificate (should be GRANTED -> HTTP 200)"
echo "=============================================================="
kubectl exec "$POD" -- \
  curl -sk --cert /certs/client-valid.pem --key /certs/client-valid.key \
       -o /dev/null -w "HTTP %{http_code}\n" "$SERVER"
echo

echo "=============================================================="
echo " 2) NO client certificate (should be DENIED)"
echo "=============================================================="
kubectl exec "$POD" -- \
  curl -sk -o /dev/null -w "HTTP %{http_code}\n" "$SERVER" \
  || echo ">>> handshake FAILED: no client certificate sent"
echo

echo "=============================================================="
echo " 3) FORGED (self-signed) client certificate (should be DENIED)"
echo "=============================================================="
kubectl exec "$POD" -- \
  curl -sk --cert /certs/rogue.pem --key /certs/rogue.key \
       -o /dev/null -w "HTTP %{http_code}\n" "$SERVER" \
  || echo ">>> handshake FAILED: client certificate not trusted"
