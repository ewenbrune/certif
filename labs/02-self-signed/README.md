# Lab 02 — Self-signed certificate

Now the app is served over **HTTPS** with a certificate *we* generated — but
with **no Certificate Authority** behind it.

```bash
bash labs/02-self-signed/deploy.sh
```

## Try
```bash
# Encrypted, but the client does NOT trust the cert -> error
curl --noproxy '*' -v --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/
#   expect: "self-signed certificate" / "unable to get local issuer certificate"

# Bypass the warning to confirm the traffic IS encrypted (-k = insecure)
curl --noproxy '*' -vk --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/

# Inspect the certificate actually served
echo | openssl s_client -connect 127.0.0.1:443 -servername app.tls.local \
  2>/dev/null | openssl x509 -noout -subject -issuer
#   issuer == subject == CN=app.tls.local  (it vouches for itself)
```

---

## Step 1 — how the certificate is made

`labs/02-self-signed/generate-cert.sh` runs a single `openssl` command:

```bash
openssl req -x509 -nodes -newkey rsa:2048 ... -subj "/CN=app.tls.local" \
    -addext "subjectAltName=DNS:app.tls.local"
```

`-req -x509` is the important part: it creates a **self-signed** certificate,
meaning **the certificate's own private key signs its own certificate**. There
is no third party — no CA — vouching for anything. That's why `openssl
s_client` shows `issuer == subject`: the certificate is both the subject *and*
its own issuer.

> **self-signed** = "I sign my own certificate." Useful for testing, terrible
> for real trust, because *anyone* can generate one claiming to be anything.

## Step 2 — how the cert reaches nginx

The cert + key are wrapped into a Kubernetes Secret of type `tls` and referenced
by the Ingress:

```bash
kubectl create secret tls app-tls --cert=tls.crt --key=tls.key ...
```
```yaml
# labs/02-self-signed/ingress.yaml
spec:
  tls:
  - hosts: [app.tls.local]
    secretName: app-tls      # <- the TLS secret
```

ingress-nginx loads this cert and terminates TLS on port **443** — the
connection is now encrypted.

## Step 3 — why the client rejects it

During the TLS handshake nginx presents the self-signed cert. The client does
two checks:

1. **Is the hostname on the certificate?** — yes, `SAN: app.tls.local` matches.
2. **Do I trust the issuer (CA) that signed it?** — **no.** The issuer is the
   server itself, which is not in the client's trust store (`/etc/ssl/certs`).

Check 2 fails → curl aborts with `unable to get local issuer certificate` /
`self-signed certificate`.

### The subtle point
Run the curl **with `-k`** (insecure) and it *succeeds* — a padlock appears, the
data is encrypted and travels safely. So encryption is working fine. What's
failing is **identity/trust**, not encryption.

---

## The lesson

- **Encryption ≠ trust.** We have a perfectly good TLS connection to *someone*,
  but we can't tell *who*.
- A self-signed cert vouches only for itself — and so does an attacker's forged
  self-signed cert. **This exact weakness is what Lab 04 exploits** to slip a
  fake certificate into a "trusted" session.

## Cleanup
```bash
kubectl delete ingress demo-app
kubectl delete secret app-tls
```
