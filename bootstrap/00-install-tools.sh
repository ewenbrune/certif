#!/usr/bin/env bash
# Installs kind + kubectl into ~/.local/bin (no sudo required).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="${KUBE_BIN:-$HOME/.local/bin}"
mkdir -p "$BIN"

# Pin the component versions here for reproducibility.
# Note: kubectl is pinned because cdn.dl.k8s.io's stable.txt lookup is flaky (503).
KIND_VERSION="${KIND_VERSION:-v0.26.0}"
KUBECTL_VERSION="${KUBECTL_VERSION:-v1.31.6}"

install_kind() {
  if command -v kind >/dev/null 2>&1; then
    echo "[ok] kind already installed: $(kind --version)"
    return
  fi
  echo "[..] installing kind ${KIND_VERSION}"
  curl -fsSL -o "${BIN}/kind" \
    "https://kind.sigs.k8s.io/dl/${KIND_VERSION}/kind-linux-amd64"
  chmod +x "${BIN}/kind"
  echo "[ok] kind installed to ${BIN}/kind"
}

install_kubectl() {
  if command -v kubectl >/dev/null 2>&1; then
    echo "[ok] kubectl already installed: $(kubectl version --client 2>/dev/null | head -1)"
    return
  fi
  echo "[..] installing kubectl ${KUBECTL_VERSION}"
  curl -fsSL -o "${BIN}/kubectl" \
    "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"
  chmod +x "${BIN}/kubectl"
  echo "[ok] kubectl installed to ${BIN}/kubectl"
}

install_kind
install_kubectl

echo
echo "Done. Add ${BIN} to your PATH if it is not already:"
echo "  export PATH=\"${BIN}:\$PATH\""
