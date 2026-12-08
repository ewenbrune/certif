#!/usr/bin/env python3
"""A deliberately INSECURE non-browser client.

Demonstrates the single worst flaw in app/SDK TLS code: certificate
verification DISABLED. With verification off, the client accepts ANY
certificate — including the attacker's forged one — so the man-in-the-middle
succeeds with NO rogue CA installed anywhere.

Equivalent to:
  - Python `requests`:          requests.get(url, verify=False)
  - Android HTTP client:        ALLOW_ALL_HOSTNAME_VERIFIER
  - curl:                       curl -k
  - JS/Node TLS stacks:         rejectUnauthorized: false
Uses only the Python standard library, through the mitmproxy attacker.
"""
import ssl
import urllib.request

PROXY = "http://127.0.0.1:8080"          # the attacker (mitmproxy)
URL = "https://app.tls.local/"           # the "target site"

# --- the fatal flaw: an unverified SSL context -----------------------------
# The client will not check the certificate issuer at all. No trust store
# is consulted, so the attacker's forged cert is accepted immediately.
ctx = ssl._create_unverified_context()

# Route traffic through the attacker's proxy (like being on a hostile network).
proxy_handler = urllib.request.ProxyHandler({"http": PROXY, "https": PROXY})
opener = urllib.request.build_opener(
    proxy_handler,
    urllib.request.HTTPSHandler(context=ctx),
)

resp = opener.open(URL, timeout=15)
body = resp.read().decode(errors="replace")

print(f"HTTP status     : {resp.status}")
print("Server verified : NO  (attacker's forged cert accepted)")
print(f"Body length     : {len(body)} bytes")
print("PWNED marker    :", "PWNED-BY-MITM" in body)
