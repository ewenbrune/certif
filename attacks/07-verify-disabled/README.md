# Attack D — TLS verification disabled (a non-browser client's fatal flaw)

Labs 04/05 showed what happens when a client **installs the wrong CA**.
This lab shows something even more dangerous: what happens when a client
**doesn't verify certificates at all** — the default behaviour of far too much
non-browser software (mobile apps, SDKs, CLIs, IoT).

> Prerequisite: `bash labs/03-ca-signed/deploy.sh` so the *real* app is up.

```bash
# 1. Start the attacker (same MITM as Lab 04)
bash attacks/07-verify-disabled/run-attacker.sh

# 2. Run the three clients
bash attacks/07-verify-disabled/run-victim.sh

# 3. Watch the attacker log decrypted traffic
docker logs -f mitm-verify
```

---

## What this lab proves

In Labs 04/05 the attack only worked **if the attacker's CA was installed**
(`--cacert "$MITCA"`). That's the browser's strong model — bad, but at least it
needs a mistake on your part.

**Here, no CA is installed at all.** The client simply skips the certificate
check, so the attacker's forged certificate is accepted instantly. The whole
trust chain — the thing every other lab built — is thrown away by one line of
(sloppy) client code.

## The three clients, same attacker

| # | Client | Verifies certs? | Result |
|---|--------|-----------------|--------|
| 1 | Well-behaved `curl` | **Yes** | ❌ Rejected: `unable to get local issuer certificate` |
| 2 | `curl -k` ("insecure") | **No** | ✅ Loads + carries the attacker's `PWNED-BY-MITM` marker |
| 3 | Python stdlib client | **No** (`_create_unverified_context`) | ✅ Same — fully read |

The difference between row 1 and rows 2–3 is a **single flag** (`-k`) or a
**single function call** (`verify=False`). That's how thin the line is between
"invisible on the network" and "fully compromised traffic."

## The offending code, annotated

`insecure-client.py` uses only the Python standard library:

```python
ctx = ssl._create_unverified_context()   # <-- the fatal flaw
```

and connects through the attacker's proxy. Because verification is off, the
client accepts the attacker's MITM certificate, and the fetched page still
contains the injected `PWNED-BY-MITM` comment — proof the attacker read and
modified the traffic, with no CA ever installed.

This one call is the same as, in other stacks:

| Stack | The "flag that disables the warning" |
|-------|--------------------------------------|
| Python `requests` | `verify=False` |
| curl / wget | `-k` / `--no-check-certificate` |
| Node.js `https` / axios | `rejectUnauthorized: false` |
| Android HTTP clients | `ALLOW_ALL_HOSTNAME_VERIFIER` |
| Java / OkHttp | a trusting `HostnameVerifier` / test `TrustManager` |

**Rule of thumb:** if a client accepts a certificate unconditionally, TLS is
performing *zero* security for that client — it's just overhead.

## Why browsers mostly don't fall for this (and apps do)

- Browsers **verify by default**, show scary warnings, enforce **HSTS/preload**,
  and refuse to click past errors on preloaded domains.
- Apps/libraries **inherit none** of that. They often ship with verification
  off (for "simplicity," legacy, or bad examples) and there's **no UI** to warn
  anyone — the failure is silent.

This is exactly the "non-browser software" weakness from the discussion: an
on-path attacker (like the Wi-Fi AP owner from your question) succeeds against
misconfigured apps with **no trust-store compromise at all**.

## The lesson

- **Certificate validation is the *entire* point of TLS.** Turn it off and you
  have encryption with no authenticity — anyone can impersonate any site.
- On hostile networks, the attacker doesn't need to own your trust store if the
  *application* agrees to skip the check.
- The correct fix is the one you already built elsewhere: verify the chain
  (Labs 02–03), pin where it matters, and for service-to-service use **mTLS**
  (Lab 06).

## Relation to the other attack labs

| Lab | What breaks the client's trust |
|-----|--------------------------------|
| **04** | Attacker's CA *installed* in the trust store |
| **05** | Same, + full site impersonation & credential theft |
| **07 (this)** | Client *skips verification* → no CA needed at all |

Labs 04/05 need the victim to trust a rogue CA. Lab 07 doesn't — which is why
"verification off" is arguably the *worse* bug.

## Cleanup
```bash
docker rm -f mitm-verify
```
