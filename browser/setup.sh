#!/usr/bin/env bash
# One-time browser setup: make app.tls.local resolvable AND trusted.
# Run this once, with your password (it calls sudo internally).
set -euo pipefail

BROWSER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

sudo bash "${BROWSER_DIR}/hosts-add.sh"
sudo bash "${BROWSER_DIR}/trust-ca.sh"

echo
echo "Done. Open your browser at:"
echo "    https://app.tls.local/"
echo
echo "For Lab 01 (plain HTTP, no trust needed) use:"
echo "    http://app.tls.local/"
