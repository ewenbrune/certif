# TLS Certificate Lab for Kubernetes

A hands-on lab to **understand, practice, and attack** TLS certificates inside a
local Kubernetes cluster. Runs entirely on your machine (Ubuntu 24.04 + Docker)
— no cloud, no external network.

## Contents

| Lab | Topic | Goal |
|-----|-------|------|
| [`labs/01-no-tls`](labs/01-no-tls)            | No certificate (plain HTTP)          | See that there is no encryption or identity |
| [`labs/02-self-signed`](labs/02-self-signed)  | Self-signed certificate              | Encrypted but not trusted |
| [`labs/03-ca-signed`](labs/03-ca-signed)      | CA-signed (trusted) certificate      | How the trust chain works |
| [`attacks/04-https-mitm`](attacks/04-https-mitm)             | Rogue-CA HTTPS interception          | A padlock is worthless without the right CA |
| [`attacks/05-dns-credential-capture`](attacks/05-dns-credential-capture) | DNS poisoning + credential capture   | The full kill chain |
| [`attacks/06-mtls-service`](attacks/06-mtls-service)         | mTLS / service impersonation         | Server-side client verification |
| [`attacks/07-verify-disabled`](attacks/07-verify-disabled)   | TLS verification disabled (non-browser client) | A client that skips cert checks gets read with **no CA installed** |

## Prerequisites
- Docker (already running)
- `bash`, `curl`, `openssl`
- Internet access to pull images / binaries (first run only)

## Quickstart

```bash
# 1. Install kind + kubectl (to ~/.local/bin)
bash bootstrap/00-install-tools.sh
export PATH="$HOME/.local/bin:$PATH"

# 2. Create the kind cluster + install ingress-nginx
bash bootstrap/01-create-cluster.sh

# 3. Run the labs in order
bash labs/01-no-tls/deploy.sh
bash labs/02-self-signed/deploy.sh
bash labs/03-ca-signed/deploy.sh

# 4. Run the attacks
bash attacks/04-https-mitm/run-attacker.sh
bash attacks/04-https-mitm/run-victim.sh

bash attacks/05-dns-credential-capture/run-scam.sh
bash attacks/05-dns-credential-capture/run-victim.sh

bash attacks/06-mtls-service/deploy.sh
bash attacks/06-mtls-service/run-client.sh
```

> All applications are reached via `curl --noproxy '*' --resolve
> app.tls.local:PORT:127.0.0.1` so you never touch `/etc/hosts` and bypass any
> corporate HTTP proxy configured on this machine.

## How apps are reached
- kind maps host ports `80` and `443` to the cluster's ingress-nginx.
- The demo app lives at the hostname `app.tls.local` (an internal alias).
- We use `curl --noproxy '*' --resolve` to point that hostname at `127.0.0.1`
  without touching `/etc/hosts` and to ignore any HTTP(S)_PROXY on the host.

## Repo layout
```
bootstrap/        Install tools, create the cluster, teardown
ca/               Local PKI (Root -> Intermediate) + leaf signing
shared/           Demo app (nginx) + fake-login page used by attack B
labs/01..03       The three "positive" certificate scenarios
attacks/04..06    The three attack scenarios
.runtime/         All generated certs/keys/CA material (git-ignored)
```

## Important notes
- **Educational only.** Everything stays local; don't point this at real
  production or internet-facing services.
- Generated secrets (`.runtime/`) are git-ignored and created fresh by each
  scenario. Manifests and source are committed.
- Run the attacks through `labs/03-ca-signed` for the most realistic results
  (the real app should be up, with its CA-signed cert).

## Teardown
```bash
docker rm -f mitm-lab mitm-scam 2>/dev/null || true
bash bootstrap/teardown.sh
```

## Troubleshooting & environment notes
- **Corporate HTTP(S) proxy on the host:** this machine sets `http_proxy` etc.
  All lab `curl` commands against the cluster use `--noproxy '*'` so they bypass
  it. If you edit the scripts, keep that flag on the direct-connection curls
  (but NOT on the MITM `--proxy` commands, which must use the proxy).
- **mitmproxy image fails to start with its default entrypoint** (`usermod:
  group ... does not exist`) because the mounted cert volume belongs to a
  non-standard uid. The attack scripts therefore override the entrypoint with
  `--entrypoint mitmdump` and run as root. Keep that override if you change
  them.
- **`--ssl-insecure` and `--set connection_strategy=lazy`** on the attacker are
  intentional: the attacker doesn't validate the upstream server (realistic),
  and lazy mode lets the fake-site addon answer without trying to reach an
  upstream host.
- **Don't `docker stop` every container on the host** — that also kills the
  kind control-plane node. If the cluster node stops, restart it with
  `docker start tls-lab-control-plane`.
