#!/usr/bin/env bash
# Lab 02 — generate a SELF-SIGNED certificate for app.tls.local.
# Material is written to .runtime/lab02/ (git-ignored).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${ROOT}/.runtime/lab02"
mkdir -p "$OUT"

if [[ -f "$OUT/tls.crt" && -f "$OUT/tls.key" ]]; then
  echo "[ok] self-signed cert already generated"
else
  echo "[..] generating a SELF-SIGNED cert for app.tls.local"
  openssl req -x509 -nodes \
    -newkey rsa:2048 \
    -keyout "$OUT/tls.key" \
    -out "$OUT/tls.crt" \
    -days 365 \
    -subj "/CN=app.tls.local" \
    -addext "subjectAltName=DNS:app.tls.local" \
    -addext "keyUsage=digitalSignature,keyEncipherment" \
    -addext "extendedKeyUsage=serverAuth"
  echo "[ok] cert  : ${OUT}/tls.crt"
  echo "    key   : ${OUT}/tls.key"
fi
