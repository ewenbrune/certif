#!/usr/bin/env bash
# Makes the browser able to FIND the lab app: add
#   127.0.0.1 app.tls.local
# to /etc/hosts (idempotent). Run with sudo.
set -euo pipefail

MARKER_BEGIN="# BEGIN TLS LAB"
MARKER_END="# END TLS LAB"

if grep -q "$MARKER_BEGIN" /etc/hosts; then
  echo "[ok] hosts entries already present"
  exit 0
fi

cat >> /etc/hosts <<EOF

$MARKER_BEGIN
127.0.0.1 app.tls.local
$MARKER_END
EOF

echo "[ok] added to /etc/hosts:  127.0.0.1 app.tls.local"
