#!/usr/bin/env bash
# Removes the TLS-lab hosts entries added by hosts-add.sh. Run with sudo.
set -euo pipefail

MARKER_BEGIN="# BEGIN TLS LAB"
MARKER_END="# END TLS LAB"

if ! grep -q "$MARKER_BEGIN" /etc/hosts; then
  echo "[ok] no TLS-lab hosts entries to remove"
  exit 0
fi

sed -i "/$MARKER_BEGIN/,/$MARKER_END/d" /etc/hosts
echo "[ok] removed TLS-lab entries from /etc/hosts"
