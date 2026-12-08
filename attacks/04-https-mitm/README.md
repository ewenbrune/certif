# Attack A — rogue-CA HTTPS interception (man-in-the-middle)

Labs 01–03 built up trust. **This is where we break it.** The attacker sits
between the victim and the real app, and — if the victim ever trusts the wrong
CA — silently decrypts everything.

> Prerequisite: `bash labs/03-ca-signed/deploy.sh` so the *real* app is served
> on `127.0.0.1:443`.

```bash
# 1. Start the attacker (mitmproxy on :8080, rogue CA generated)
bash attacks/04-https-mitm/run-attacker.sh

# 2. Play the victim
bash attacks/04-https-mitm/run-victim.sh

# 3. Watch the attacker decrypt traffic
docker logs -f mitm-lab
```

---

## The setup — who is who

- **Real server:** ingress-nginx serving `app.tls.local` with a CA-signed cert
  (trusted — Lab 03).
- **Attacker:** a `mitmproxy` container (`mitm-lab`) listening on `127.0.0.1:8080`.
  mitmproxy generates its **own CA** (`.runtime/mitm/mitmproxy-ca-cert.pem`) and
  issues certificates for any hostname it's asked to stand in for — in this
  case `app.tls.local`.
- **Victim (you):** `curl` told to route everything through the attacker's
  proxy port.

---

## What happens, step by step

**1. The victim asks for `https://app.tls.local` through the proxy.**
Curl opens an HTTP `CONNECT` tunnel to `127.0.0.1:8080` (the attacker), asking
for `app.tls.local:443`.

**2. The attacker performs two handshakes — this is the whole trick.**

- *With the victim:* it presents a **forged certificate** for `app.tls.local`,
  signed by the **attacker's** CA. On the verbose trace you saw exactly this:
  ```
  subject: CN=app.tls.local
  issuer:  CN=mitmproxy ; O=mitmproxy     <- the attacker's CA
  ```
- *With the real server:* it connects to the real `app.tls.local:443` and does a
  normal SSL handshake as a client.

The attacker now holds the plaintext of **both** sides and shuffles bytes
between them — a textbook MITM (TLS-terminating proxy).

**3. The addon `mitm-addon.py` proves we've been inside.**
```python
def request(flow):           # for each decrypted request
    print("[ATTACKER] INTERCEPTED: ...")
    flow.request.headers["X-Intercepted-By"] = "attacker-proxy"

def response(flow):          # for each decrypted response
    ... "<!-- PWNED-BY-MITM: this page travelled through the attacker. -->"
```
It logs the request and injects an invisible HTML comment into the page body.
If that comment appears in your `curl` output, the page **physically passed
through the attacker** — irrefutable proof of interception.

---

## The two outcomes (run them both)

| Victim trusts attacker CA? | Result |
|----------------------------|--------|
| **No**  (`run-victim.sh` step 1) | `unable to get local issuer certificate` — **the attack fails here**. This is the Lab 02/03 validation working. |
| **Yes** (`--cacert "$MITCA"`, step 2) | Page loads, with the `PWNED-BY-MITM` marker injected + attacker logs `INTERCEPTED`. **The attack succeeds.** |

The only thing separating "safe" from "owned" is **whether the attacker's CA is
in the trust store.**

---

## Why `--ssl-insecure` in `run-attacker.sh`?

The attacker, acting as a *client* to the real app, would normally also
validate the real app's certificate. A real attacker **doesn't bother** — they
just want to read the traffic. `--ssl-insecure` makes mitmproxy skip that
upstream check so the MITM completes instead of dying on the real app's cert.

---

## The lesson

A padlock means "encrypted and signed by a CA I trust" — **nothing else**. If a
single rogue CA sneaks into a trust store (a real-world corporate "SSL
inspection" proxy, a malware-installed root, a mistaken user click), every
HTTPS connection under it can be secretly decrypted and even modified.

Contrast with **Lab 05**: this attack *reads and modifies* traffic; Lab 05 goes
further and *impersonates* the whole site to steal credentials.

## Cleanup
```bash
docker rm -f mitm-lab
```
