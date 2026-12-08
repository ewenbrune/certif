# Lab 01 — No certificate (plaintext HTTP)

The baseline. An app served over HTTP with **no TLS at all** — the state of the
web in the 1990s, before HTTPS became the default.

```bash
bash labs/01-no-tls/deploy.sh

# Open the app (HTTP, port 80)
curl --noproxy '*' -v --resolve app.tls.local:80:127.0.0.1 http://app.tls.local/
```

---

## What is actually on the wire

When you type `http://app.tls.local`, the client sends a *plaintext* request:

```
GET / HTTP/1.1
Host: app.tls.local
User-Agent: curl/8.5.0
...
```

No encryption, no key exchange — the HTTP request and the HTML response travel
as readable ASCII. `curl -v` prints the request **exactly as it's sent**, which
is why you can read it directly.

In `labs/01-no-tls/ingress.yaml` the Ingress has **no `tls:` block**, so
ingress-nginx simply forwards on port **80** to the `demo-app` Service plaintext.

### Prove it on the wire
Run `tcpdump` in a second terminal, then re-run the curl:
```bash
sudo tcpdump -i any -A port 80
```
`-A` prints the payload as ASCII. You will literally **read** the request and
response — the same way anyone on the network path between client and server
could.

---

## The two fundamental guarantees that are missing

TLS provides two things. This lab has **neither**:

1. **Confidentiality** — a listener (a Wi-Fi sniffer, a router, an ISP) can
   read everything. This is the "no encryption" problem.
2. **Authentication / identity** — the client has no way to know *who* is
   actually serving the page. It could be the real app… or anyone impersonating
   it. This is the "no identity" problem.

Both will be fixed — partially and then properly — in Labs 02 and 03, and both
will be weaponized against you in the attack labs.

---

## Why this matters for the rest of the lab

Every later scenario builds the answer to these two missing guarantees:
- **Lab 02** adds encryption but not trustworthy identity.
- **Lab 03** adds trustworthy identity (a CA chain).
- **Labs 04–06** show attackers abusing the gap between "encrypted" and
  "actually who I think it is."

## Cleanup
```bash
kubectl delete ingress demo-app
```
(Keep or delete the app deployment as you like.)
