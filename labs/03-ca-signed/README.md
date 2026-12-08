# Lab 03 — CA-signed (trusted) certificate

The "real world" setup — and the payoff of Labs 01 and 02. A Certificate
Authority that the client **trusts** vouches for the server's identity. We build
a two-tier lab PKI (**Root CA → Intermediate CA → leaf**) with `openssl` and sign
the app's certificate with it.

```bash
bash labs/03-ca-signed/deploy.sh
```

## Try
```bash
# Client WITHOUT the lab CA installed -> still NOT trusted
curl --noproxy '*' --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/

# Client that TRUSTS the lab Root CA -> success, no warning
curl --noproxy '*' --cacert .runtime/ca/trust.pem \
     --resolve app.tls.local:443:127.0.0.1 https://app.tls.local/

# See the full chain the server presents (leaf + intermediate)
echo | openssl s_client -connect 127.0.0.1:443 -servername app.tls.local \
  2>/dev/null | grep -A1 "Certificate chain"

# Inspect the leaf certificate details
openssl x509 -in .runtime/leaf/app.tls.local/cert.pem -noout -text | head -30
```

---

## Step 1 — build a mini-PKI (why Root → Intermediate → leaf?)

`ca/init-ca.sh` creates a hierarchy of CAs:

```
Root CA (self-signed, .runtime/ca/root/)
   └── Intermediate CA  (.runtime/ca/intermediate/)
         └── Leaf cert for app.tls.local  (.runtime/leaf/app.tls.local/)
```

Why two levels instead of one? **Abstraction / containment.** The Root CA is
deliberately kept offline and never signs server certs directly. If the
Intermediate is ever compromised, the Root can revoke *just* the Intermediate
and issue a fresh one — the Root itself stays clean. Real-world CAs (Let's
Encrypt, DigiCert) use exactly this pattern, and browsers are being pushed
toward requiring it.

- **Root CA** — self-signed: it is its own trust anchor. `openssl genrsa` +
  `openssl req -x509`.
- **Intermediate CA** — signed by the Root, with `pathlen:0` (it can't sign
  further CAs, only leaf certs).
- **Leaf cert** — signed by the Intermediate, carries the `app.tls.local` name.

`ca/sign-leaf.sh` does the leaf signing: it generates a key + CSR, then
`openssl ca` signs it with the Intermediate CA's key.

## Step 2 — the trust chain (the heart of it)

Trust is **delegated**, not invented:

1. Server offers a certificate whose signature traces back: `leaf ← signed by
   the Intermediate ← signed by the Root`.
2. The client only needs to **trust one anchor**: the Root CA.
3. Because the Root digitally signed the Intermediate, and the Intermediate
   signed the leaf, the client can verify the whole chain in one step.

This is why the client succeeds only when given the Root — via `--cacert
.runtime/ca/trust.pem` (which bundles Root + Intermediate). Curl's `--cacert`
is "this is a CA I trust"; browsers use a system trust store at
`/etc/ssl/certs`.

### Why the two curl results differ
- **No `--cacert`** → the client doesn't know the Root, so it can't verify the
  chain → `unable to get local issuer certificate`. (Same as Lab 02.)
- **With `--cacert`** → chain validates back to a trusted Root → **success**,
  the padlock means something real this time.

### The `fullchain` detail
The `app-tls` Secret contains `fullchain.pem` = **leaf + Intermediate**, so the
server presents the whole chain and the client doesn't have to *guess* who the
Intermediate is. This is precisely how real `SSL_Certificate` chains work.

---

## The lesson

- **Location of trust:** the client doesn't verify the server directly — it
  verifies that the server's certificate chains up to a CA it *already*
  trusts.
- **Trust is transitive but anchored:** the Root CA is the single point of
  trust. Whoever controls a trusted Root controls every connection under it.
  (That's the whole premise of the attack labs.)
- Now that the client trusts a known CA, a *different* CA's certificate (e.g.
  an attacker's) will be **rejected** — the foundation the attacks in Lab 04
  rely on.

## Cleanup
```bash
kubectl delete ingress demo-app
kubectl delete secret app-tls
```
