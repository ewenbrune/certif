#!/usr/bin/env bash
# Lab 03 — sign a server cert for app.tls.local with the lab's Intermediate CA.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Build the PKI if needed, then sign a leaf cert for the app.
bash "${ROOT}/ca/init-ca.sh"
bash "${ROOT}/ca/sign-leaf.sh" app.tls.local "DNS:app.tls.local"
