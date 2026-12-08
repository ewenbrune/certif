# Attack B — DNS poisoning + credential capture

The nastiest of the three attacks. Instead of just *reading* traffic (Attack A),
the attacker **fully impersonates** the site and **harvests login credentials**.

```bash
# 1. Start the attacker (fake site for app.tls.local on :8080)
bash attacks/05-dns-credential-capture/run-scam.sh

# 2. Play the victim: 'visit' the site, then submit credentials
bash attacks/05-dns-credential-capture/run-victim.sh

# 3. See the stolen credentials
docker logs mitm-scam | grep CAPTURED
```

---

## The big picture — it's a 4-part chain

No single link is spectacular on its own. Each just needs a small weakness,
and together they erase the user's identity:

```
① DNS poisoning      -> the victim is sent to the WRONG place
② Rogue CA / cert    -> the connection still "looks" secure (padlock)
③ Fake site          -> the victim sees a convincing login page
④ Credential capture -> the attacker stores what the victim types
```

---

## The cast of characters

| Piece | File | Role |
|-------|------|------|
| **mitmproxy** | `run-scam.sh` → Docker `mitm-scam` on `127.0.0.1:8080` | The attacker. A TLS man-in-the-middle proxy. |
| **The addon** | `mitm-scam.py` | The attacker's "brain" — what to serve and what to steal. |
| **Fake login page** | `shared/fake-login/index.html` | A convincing login form, mounted into the container. |
| **Rogue CA** | `.runtime/mitm/mitmproxy-ca-cert.pem` | The attacker's own Certificate Authority. |
| **The victim** | `run-victim.sh` → curl | A user who (unwittingly) trusts the attacker's CA. |

---

## Link ① — DNS poisoning: how the victim gets sent to the attacker

In the wild the attacker corrupts a DNS server, hijacks a router, or spoofs a
DHCP response so that `https://app.tls.local` resolves to the **attacker's** IP
instead of the real server's.

Here we simulate that with `--proxy http://127.0.0.1:8080`:
- Normal HTTPS: your client connects **directly** to the server on port 443.
- Here: the victim is told "route all your traffic through `127.0.0.1:8080`" —
  the equivalent of DNS saying "app.tls.local is the attacker." The victim never
  reaches the real `app.tls.local`; the attacker stands in for it.

> In a browser this mirrors a malicious proxy setting, a poisoned DNS entry, or
> ARP spoofing on a LAN — the attacker becomes the "destination."

---

## Link ② — the rogue CA: why the padlock still appears 🔒

This is the subtle part, and the direct payoff of **Labs 02 and 03**.

When the victim asks for `https://app.tls.local`, it triggers a TLS handshake
**with the attacker**:
- The attacker (mitmproxy) generates a certificate claiming to be
  `app.tls.local`, **signed by the attacker's own CA**
  (`.runtime/mitm/mitmproxy-ca-cert.pem`).
- The victim checks: *"Do I trust the CA that signed this cert?"*
  - If **no** → the warning from Lab 02 (`unable to get local issuer
    certificate`) — the attack dies here. ✅ **That's validation working.**
  - If **yes** (the attacker's CA is in the trust store — malware installed it,
    a corporate "SSL inspection" CA, or the user clicked "I trust this anyway")
    → the padlock appears and the handshake proceeds. 🔒

The lab simulates the "yes" with `--cacert "$MITCA"`.

> **The lesson:** the padlock only means "this connection is encrypted **and
> signed by a CA I trust**." It says **nothing** about whether the *site* is the
> real one. The attacker controls both the padlock *and* the fake certificate.

---

## Link ③ — the fake site: what the attacker serves

The addon's `request()` is the whole impersonation logic:

```python
if flow.request.method == "GET":
    flow.response = http.Response.make(200, FAKE_PAGE, ...)
```

When the victim does `GET /`, mitmproxy hands the request to `request()`. Because
the attacker was started with `--set connection_strategy=lazy`, mitmproxy
**never contacts any real server** — the addon answers directly from the mounted
`shared/fake-login/index.html`. The attacker *is* the entire site, as far as the
victim can tell.

---

## Link ④ — capturing the credentials

```python
elif flow.request.method == "POST" and flow.request.path == "/login":
    data = dict(flow.request.urlencoded_form)
    CAPTURED.append(data)
    print(f"[ATTACKER] *** CAPTURED CREDENTIALS ***: {data}")
```

- The victim fills in the form and clicks **Sign in**, sending `POST /login`
  with the form fields.
- The addon reads the form body (`urlencoded_form`) and **prints it to the
  attacker's log** → `{'username': 'alice', 'password': 'S3cr3tP@ss'}`.
- It answers "Sign in failed. Please try again." so the victim thinks they
  mistyped — the attacker already has the password.

View the stolen data:
```bash
docker logs mitm-scam | grep CAPTURED
```

---

## Why the curl args matter

In `run-victim.sh`:
- `--proxy http://127.0.0.1:8080` — the "DNS poisoning" (route to attacker).
- `--cacert "$MITCA"` — the "blindly trusted rogue CA" (makes the fake cert valid).

Drop **either** one and the attack changes character:
- No proxy → the victim goes to the real app; nothing is stolen.
- Proxy but **no** `--cacert` → the attack stops dead at link ② with the
  untrusted-cert error (exactly like Lab 02). **Try this — it's the single most
  instructive variation.**

---

## How this differs from Attack A (Lab 04)

| | **Attack A (04)** | **Attack B (05)** |
|---|---|---|
| Attacker does | Decrypts traffic in transit | Fully impersonates the site |
| Reaches real server? | Yes (forwards to it) | **No** — answers from memory |
| Steals | What is observed | Credentials submitted by the user |
| addon flag | `--ssl-insecure` (skip upstream verify) | + `--set connection_strategy=lazy` (never dial upstream) |

Both rely on the exact same weakness: **the victim trusts the wrong CA.**

---

## Real-world defenses

- **Never add unknown CAs to your trust store.** That single rogue-CA trust is
  what turns the padlock into a lie.
- **HSTS** (`Strict-Transport-Security`) forces HTTPS for a domain and refuses
  certificate exceptions — users can't just click past the warning.
- **Certificate transparency / public-key pinning** — a cert for `app.tls.local`
  issued by an unexpected CA gets noticed.
- **DNSSEC** — makes DNS poisoning much harder by signing DNS answers.
- **Multi-factor auth** — a stolen password is useless without the second
  factor (which is why attackers also go after *sessions*, not just passwords).

---

## Cleanup
```bash
docker rm -f mitm-scam
```
