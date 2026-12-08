#!/usr/bin/env bash
# Removes the lab Root CA from the system store + NSS DB. Run with sudo.
set -euo pipefail

echo "[..] removing lab Root CA from system store"
rm -f /usr/local/share/ca-certificates/tls-lab-root.crt
if grep -q "tls-lab-root" /etc/ca-certificates.conf 2>/dev/null; then
  sed -i "/tls-lab-root/d" /etc/ca-certificates.conf
fi
update-ca-certificates

if command -v certutil >/dev/null 2>&1 && [[ -d /etc/pki/nssdb ]]; then
  echo "[..] removing from system NSS DB"
  certutil -d sql:/etc/pki/nssdb -D -n "TLS Lab Root" 2>/dev/null || true
fi

echo "[ok] lab Root CA removed from system trust."
