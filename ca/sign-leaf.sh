#!/usr/bin/env bash
# Signs a leaf (server/client) certificate with the Intermediate CA.
# Usage: sign-leaf.sh <CN> <SAN> [SAN...]
#   e.g. sign-leaf.sh app.tls.local DNS:app.tls.local
# Output goes to .runtime/leaf/<CN>/  (key.pem, cert.pem, fullchain.pem)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CA="${ROOT}/.runtime/ca"

CN="${1:?usage: sign-leaf.sh <CN> <SAN> [SAN...]}"
shift

if [[ ! -f "$CA/intermediate.cnf" ]]; then
  echo "[err] PKI not initialised. Run: ca/init-ca.sh"
  exit 1
fi

# Build a comma-separated SAN list from the args.
SAN=""
for s in "$@"; do
  SAN="${SAN}${SAN:+,}${s}"
done
if [[ -z "$SAN" ]]; then
  echo "[err] at least one SAN is required (e.g. DNS:app.tls.local)"
  exit 1
fi

DIR="${ROOT}/.runtime/leaf/${CN}"
mkdir -p "$DIR"

echo "[..] generating key + CSR for ${CN}  (SAN: ${SAN})"
openssl genrsa -out "$DIR/key.pem" 2048 2>/dev/null
openssl req -new -key "$DIR/key.pem" -out "$DIR/request.csr" \
  -subj "/CN=${CN}" -addext "subjectAltName=${SAN}"

echo "[..] signing certificate with the Intermediate CA"
openssl ca -batch -config "$CA/intermediate.cnf" \
  -extensions v3_leaf -days 825 -notext \
  -in "$DIR/request.csr" -out "$DIR/cert.pem"

# fullchain = leaf + intermediate (present to clients so they can build the chain)
cat "$DIR/cert.pem" "$CA/intermediate/certs/intermediate.cert.pem" \
    > "$DIR/fullchain.pem"

echo "[ok] leaf certificate for ${CN}:"
echo "  key       : ${DIR}/key.pem"
echo "  cert      : ${DIR}/cert.pem"
echo "  fullchain : ${DIR}/fullchain.pem"
