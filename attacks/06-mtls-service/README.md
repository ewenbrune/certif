# Attack C — mTLS / service impersonation

So far the server only had to *prove itself* to the client. This lab flips it:
the **client must also prove itself to the server** — mutual TLS (mTLS). It's
the standard way services authenticate each other *inside* a cluster or company
network.

```bash
# 1. Generate certs + deploy the server & client pods
bash attacks/06-mtls-service/deploy.sh

# 2. Try to impersonate / call the server legitimately
bash attacks/06-mtls-service/run-client.sh
```

---

## The cast of characters

`generate-certs.sh` builds four identities with the lab PKI, then loads them
into a Kubernetes Secret named `mtls`:

| Identity | File | What it is |
|----------|------|------------|
| **server** | `server.pem` / `server.key` | The nginx server's TLS identity (`SAN: server-svc`) |
| **client-ca** | `client-ca.pem` | The CA certs the server trusts to verify clients (`trust.pem`) |
| **client (valid)** | `client-valid.pem/.key` | A legitimate client, signed by the lab PKI |
| **client (rogue)** | `rogue.pem/.key` | A **forged** self-signed client cert, NOT signed by the lab PKI |

## What makes the server demand a client certificate

`attacks/06-mtls-service/deploy.yaml` mounts a custom nginx config:

```nginx
server {
    listen 8443 ssl;
    ssl_certificate         /etc/nginx/tls/server.pem;      # server's own identity
    ssl_certificate_key     /etc/nginx/tls/server.key;
    ssl_client_certificate  /etc/nginx/tls/client-ca.pem;   # WHO to trust as clients
    ssl_verify_client       on;                              # <- DEMAND a client cert
    ...
}
```

The line `ssl_verify_client on` is the heart of mTLS: during the TLS handshake,
nginx not only presents its own certificate, it **requests and verifies one from
the client**. Only a client certificate whose signature chains back to
`client-ca.pem` is accepted.

## The three attempts — and why they differ

`run-client.sh` executes curl *inside* the client pod against
`https://mtls-server:8443/`:

| # | Client presents | Result | Why |
|---|-----------------|--------|-----|
| 1 | **Valid** lab-signed client cert | **200** | Chain verifies back to `client-ca.pem`. |
| 2 | **Nothing** | **400** | `ssl_verify_client on` — no cert supplied. |
| 3 | **Forged** self-signed client cert | **400** | Cert signed by an unknown CA → not in `client-ca.pem`. |

The key insight is case 3: the client *has* a certificate and the matching
private key, but the server still says **no**, because the *signature* on that
certificate doesn't trace back to a CA the server trusts.

> **Certificate ≠ identity.** Identity comes from *who signed it*, not from
> carrying a cert. A forged cert with a valid key pair is still rejected because
> its **issuer** is untrusted.

## Why this closes the impersonation hole

- In **Lab 02/03** only the server proved who it was; a *client* could be anyone.
- With **mTLS**, both sides must authenticate. Even if an attacker steals a
  client's *certificate and key* (case 1 material), they'd have to prove
  possession of the **private key** every handshake — and any *forged*
  replacement (case 3) fails because it isn't signed by a trusted CA.
- This is how service meshes (Istio/Linkerd), and systems like SPIFFE/SPIRE,
  secure pod-to-pod traffic.

---

## The lesson

mTLS is the completion of the same thread running through the whole lab:

1. Labs 01–03: the **server** proves its identity to a trusted CA.
2. Lab 04–05: attackers abuse a **rogue trusted CA** to defeat that.
3. Lab 06: the **client** must also prove identity — so trusting the *right*
   CAs, and keeping a strict `client-ca`, is what makes impersonation fail.

## Cleanup
```bash
kubectl delete deployment mtls-server mtls-client
kubectl delete cm mtls-server
kubectl delete secret mtls
```
