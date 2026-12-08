#!/usr/bin/env bash
# Attack C — prepare mTLS material and load it into a Kubernetes Secret.
#   * server card + key           (nginx, will REQUIRE a client cert)
#   * client-ca.pem               (who the server trusts to verify clients)
#   * client-valid cert + key     (a legitimate client, signed by the lab PKI)
#   * rogue cert + key            (a forged/self-signed client cert)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
C="${ROOT}/.runtime/mtls"
mkdir -p "$C"

bash "${ROOT}/ca/init-ca.sh"

# Server identity.
bash "${ROOT}/ca/sign-leaf.sh" server-svc "DNS:server-svc"
# Legitimate client identity.
bash "${ROOT}/ca/sign-leaf.sh" client-valid "DNS:client-valid"

# Rogue client: a self-signed cert NOT signed by the lab CA.
if [[ ! -f "$C/rogue.pem" ]]; then
  echo "[..] generating a FORGED (self-signed) client certificate"
  openssl req -x509 -nodes -newkey rsa:2048 \
    -keyout "$C/rogue.key" -out "$C/rogue.pem" -days 30 \
    -subj "/CN=rogue-client" -addext "basicConstraints=CA:FALSE"
fi

# The server trusts the lab PKI (root + intermediate) to verify client certs.
cp "${ROOT}/.runtime/ca/trust.pem" "$C/client-ca.pem"

LEAF="${ROOT}/.runtime/leaf"
cp "$LEAF/server-svc/fullchain.pem" "$C/server.pem"
cp "$LEAF/server-svc/key.pem"       "$C/server.key"
cp "$LEAF/client-valid/cert.pem"    "$C/client-valid.pem"
cp "$LEAF/client-valid/key.pem"     "$C/client-valid.key"

echo "[..] loading mTLS material into the 'mtls' Secret"
kubectl create secret generic mtls \
  --from-file=server.pem="$C/server.pem" \
  --from-file=server.key="$C/server.key" \
  --from-file=client-ca.pem="$C/client-ca.pem" \
  --from-file=client-valid.pem="$C/client-valid.pem" \
  --from-file=client-valid.key="$C/client-valid.key" \
  --from-file=rogue.pem="$C/rogue.pem" \
  --from-file=rogue.key="$C/rogue.key" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "[ok] mTLS material ready under ${C}"
