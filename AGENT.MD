# TLS Certificate Lab for Kubernetes — Agent Plan

> Educational lab to understand, practice, and attack TLS certificates inside a
> local Kubernetes cluster. Runs entirely on the local machine (Ubuntu 24.04 +
> Docker), no cloud or external network access required.

---

## 1. Objective

Learn, by hands-on practice, how TLS certificates work in Kubernetes through
three positive scenarios (no cert, self-signed, CA-signed) and three attack
scenarios (man-in-the-middle at increasing depth).

Each scenario is delivered **two ways**:

- **Scripted** — one command spins up the scenario so it can be replayed.
- **Documented** — a step-by-step `README.md` explaining every command, the
  expected output, and the lesson to take away.

---

## 2. Environment & Tooling

| Component    | Version / Choice               | Reason                                              |
|--------------|--------------------------------|-----------------------------------------------------|
| OS           | Ubuntu 24.04 LTS               | Already present                                     |
| Container    | Docker 29.10 (20 CPU / 30 GB)  | Already present, verified working                   |
| Cluster      | **kind** (Kubernetes in Docker)| Lightweight, fast create/destroy, ideal for a lab   |
| Client CLI   | `kubectl`                      | Not installed yet — bootstrap script installs it    |
| Ingress      | `ingress-nginx`                | Needed to serve apps over hostnames + TLS           |
| TLS tooling  | `openssl`                      | Already installed; used for CAs and cert generation |
| MITM tool    | `mitmproxy` (Docker container) | Rogue-CA HTTPS interception + credential capture    |

> **Pending user confirmation:** demo app image uses `nginx` (recommended) —
> a standard, dependency-free image for the web app and the fake login page.

---

## 3. Repo Layout

```
certif/
├── README.md                    # Overview, quickstart, architecture diagram
├── AGENT.MD                     # This plan
├── bootstrap/
│   ├── 00-install-tools.sh      # Install kind + kubectl (pinned versions)
│   ├── 01-create-cluster.sh     # kind create cluster + install ingress-nginx
│   ├── 02-port-forward.sh       # Expose ingress locally (localhost)
│   └── teardown.sh              # Destroy cluster + clean generated artifacts
├── ca/                          # Local CA material (generated, git-ignored)
│   ├── init-ca.sh               # Root CA, intermediate CA, config files
│   └── sign-leaf.sh             # Sign a leaf/server cert per scenario
├── shared/
│   ├── demo-app/                # nginx config + index page (echo request info)
│   └── fake-login/              # Fake login page used by MITM attack B
├── labs/
│   ├── 01-no-tls/               # Plaintext HTTP, no certificate
│   ├── 02-self-signed/          # Self-signed cert + k8s TLS secret
│   └── 03-ca-signed/            # Trusted CA-signed cert
└── attacks/
    ├── 04-https-mitm/           # Rogue-CA HTTPS interception (mitmproxy)
    ├── 05-dns-credential-capture/ # DNS poisoning + fake site + cred theft
    └── 06-mtls-service/         # mTLS service-to-service + impersonation
```

Each `labs/*` and `attacks/*` folder contains:

- **Manifests** (`deploy.yaml`, `secret.yaml`, `ingress.yaml`)
- **Scripts** (`generate-cert.sh`, `deploy.sh`, `run-attacker.sh`, `run-victim.sh`, ...)
- **`README.md`** — manual walkthrough with expected outputs and "what to observe".

---

## 4. Lab Scenario Details

### Lab 01 — No cert (plaintext HTTP)
1. Deploy the demo web app behind an ingress **without** TLS.
2. Access over HTTP (port 80) and confirm it works.
3. Capture traffic (`tcpdump` on port 80) to show the HTTP payload is **readable**
   (plaintext headers/body).
- **Lesson:** no encryption, no identity → "Not Secure"; anyone on the path can read it.

### Lab 02 — Self-signed cert
1. Generate a self-signed cert with `openssl req -x509`.
2. Create a `kubernetes.io/tls` Secret; reference it in the ingress.
3. Access over HTTPS; the padlock is **there** but **not trusted**.
4. Inspect the handshake with `curl -v` (see the chain + "self-signed" reason).
- **Lesson:** encryption alone isn't enough — the client can't *verify identity*.
  This is the exact gap a MITM attack exploits.

### Lab 03 — CA-signed (trusted) cert
1. Build a local PKI: **root CA → intermediate CA → leaf**.
2. Sign the demo app's server cert with the intermediate.
3. Add the root CA to the client trust store; re-`curl` → **no warning**.
4. Explore the chain file, SANs, validity, and `openssl x509 -text` inspection.
- **Lesson:** the trust hierarchy and why trust is delegated (root → intermediate → leaf).

### Attack A (`04-https-mitm`) — HTTPS interception (rogue CA)
1. Run `mitmproxy` as the attacker "in the middle."
2. The attacker issues its **own cert for the target domain**, signed by the
   **attacker's CA**.
3. Route the victim's traffic through the proxy (hosts entry / proxy env).
4. Demonstrate two outcomes:
   - ❌ Victim does **not** trust attacker CA → loud validation failure
     (the protection from Labs 02/03 working).
   - ✅ Victim **mistakenly trusts** attacker CA → connection "succeeds"
     but is fully decrypted/intercepted.
- **Lesson:** a padlock alone means nothing unless you trust the **right CA chain**.

### Attack B (`05-dns-credential-capture`) — DNS poisoning + credential capture
1. Attacker **controls DNS** resolution for the target domain.
2. Victim resolves `app.local` → attacker's IP → serves a **fake login page**
   via the MITM proxy (reuses rogue CA from Attack A).
3. Victim submits credentials → captured and displayed to the attacker.
- **Lesson:** the full attack chain DNS → spoofed cert → fake site → stolen creds,
  and why DNSSEC/HSTS/web-of-trust defenses exist.

### Attack C (`06-mtls-service`) — mTLS / service impersonation
1. Two in-cluster services communicating with **mutual TLS** (the server also
   verifies the client certificate, e.g. via ingress-nginx `auth-tls` annotations
   or nginx `ssl_verify_client`).
2. Try:
   - ✅ Valid client cert → access granted.
   - ❌ Stolen / forged / missing client cert → access denied.
- **Lesson:** server-side client-cert verification stops impersonation even when
  a cert is stolen, because the client must prove possession of the private key.

---

## 5. Build Order (dependencies)

1. `bootstrap/` — install tools, create cluster, install ingress, port-forward.
2. `shared/` — demo app + fake login assets (dependency for all labs/attacks).
3. `labs/01` → `labs/02` → `labs/03` (sequential; each builds on prior concepts).
4. `ca/` (PKI) — needed by Lab 03 and used as a base for the attack scenarios.
5. `attacks/04` → `attacks/05` (05 builds on 04's rogue CA).
6. `attacks/06` (independent mTLS lab).

---

## 6. Conventions & Quality

- **Idempotent scripts** — safe to re-run; generate artifacts only if missing.
- **`set -euo pipefail`** on all bash scripts.
- **Generated artifacts git-ignored** (CA keys, certs, kubeconfig) while manifests
  and source assets are committed.
- **Each scenario pins versions** (kind, kubectl, ingress-nginx, mitmproxy) in a
  single version file for reproducibility.
- **Observability callouts** in every README: "Run this → expect that → why".
- Cleanup included in every scenario so a lab can be torn down and replayed.

---

## 7. Out of Scope / Notes

- Lab is local-only for safety; no public exposure.
- Intended solely for **educational** demonstration of TLS trust mechanics.
- If the user later wants it, the same structure can target a remote cluster by
  pointing `kubectl` at an existing context (see "Existing cluster" option).
- Demo app image choice (`nginx` vs custom) awaiting user confirmation.
