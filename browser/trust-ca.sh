#!/usr/bin/env bash
# Installs the lab Root CA into the system trust store so the CA-signed app
# (Lab 03) opens in a browser WITHOUT a warning. Run with sudo.
#
#   - System store (OpenSSL/GnuTLS, and apps that read /etc/ssl/certs)
#   - System NSS database (/etc/pki/nssdb) used by Chrome on Linux
#   - Firefox uses its own store -> manual import (see browser/README.md)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CA_FILE="${ROOT}/.runtime/ca/root/certs/ca.cert.pem"

if [[ ! -f "$CA_FILE" ]]; then
  echo "[err] lab Root CA not found: ${CA_FILE}"
  echo "      Run a CA-based lab first so the PKI exists, e.g.:"
  echo "        bash labs/03-ca-signed/deploy.sh"
  exit 1
fi

echo "[..] installing lab Root CA into /usr/local/share/ca-certificates"
install -m 0644 "$CA_FILE" /usr/local/share/ca-certificates/tls-lab-root.crt
update-ca-certificates

if command -v certutil >/dev/null 2>&1; then
  if [[ -d /etc/pki/nssdb ]]; then
    echo "[..] adding lab Root CA to the system NSS DB (Chrome)"
    certutil -d sql:/etc/pki/nssdb -A -n "TLS Lab Root" -t "C,," -i "$CA_FILE" 2>/dev/null \
      || echo "      (could not modify /etc/pki/nssdb; see README for manual steps)"
  fi
else
  echo "[warn] 'certutil' (package libnss3-tools) not found; Chrome/Firefox may need manual trust."
fi

echo "[ok] lab Root CA is now trusted system-wide."
echo "    https://app.tls.local  should open WITHOUT a certificate warning."
