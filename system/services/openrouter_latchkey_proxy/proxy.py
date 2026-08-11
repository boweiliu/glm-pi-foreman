"""Local OpenAI-compatible relay that fronts OpenRouter through the latchkey gateway.

Why this exists
---------------
The pi coding agent talks to an OpenAI-compatible endpoint and *always* sends an
``Authorization: Bearer <key>`` header. The latchkey gateway injects the real
OpenRouter credential server-side and rejects requests that carry their own
``Authorization`` (two collide -> HTTP 400). So pi cannot hit the gateway
directly.

This relay bridges the gap: pi points at ``http://127.0.0.1:<port>/v1`` with a
throwaway key. The relay drops pi's ``Authorization``, adds the two latchkey
gateway headers (so the request "pretends to be" the agent that was granted the
``openrouter-inference`` permission), and forwards to
``<gateway>/gateway/https://openrouter.ai/api/v1/...``. Responses (including SSE
streams) are passed straight back.

Config
------
The gateway credentials are read, in order of precedence, from the process
environment and then from an env file (``KEY=VALUE`` lines):

  - LATCHKEY_GATEWAY                        (e.g. http://127.0.0.1:<gw-port>)
  - LATCHKEY_GATEWAY_PASSWORD
  - LATCHKEY_GATEWAY_PERMISSIONS_OVERRIDE   (signed JWT naming the granted perms)

The env file path defaults to ``data/.secrets/latchkey_gateway.env`` (gitignored)
and is overridable via ``OPENROUTER_LATCHKEY_PROXY_ENV_FILE``. Because a
supervisord service does not inherit an agent's environment, the file is the
normal source. The permissions-override JWT carries no expiry, but if the grant
is revoked or the file it points to is removed, refresh it by re-running the
OpenRouter permission request and rewriting the env file.
"""

import os
import sys
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

_UPSTREAM_BASE = "https://openrouter.ai/api/v1"
_PORT = int(os.environ.get("OPENROUTER_LATCHKEY_PROXY_PORT", "8085"))
_ENV_FILE = Path(
    os.environ.get(
        "OPENROUTER_LATCHKEY_PROXY_ENV_FILE", "data/.secrets/latchkey_gateway.env"
    )
)

# Hop-by-hop and auth headers we must not forward upstream. Authorization is
# dropped so the gateway's injected credential is the only one; Accept-Encoding
# is dropped so upstream returns an uncompressed body we can stream verbatim.
_DROP_REQUEST_HEADERS = frozenset(
    {
        "authorization",
        "host",
        "content-length",
        "connection",
        "accept-encoding",
        "keep-alive",
        "proxy-authorization",
        "te",
        "trailer",
        "transfer-encoding",
        "upgrade",
    }
)
_DROP_RESPONSE_HEADERS = frozenset(
    {
        "connection",
        "keep-alive",
        "transfer-encoding",
        "content-encoding",
        "content-length",
        "trailer",
        "te",
        "upgrade",
    }
)


def _load_gateway_config() -> tuple[str, str, str]:
    """Return (gateway_base_url, gateway_password, permissions_override_jwt)."""
    values: dict[str, str] = {}
    if _ENV_FILE.exists():
        for line in _ENV_FILE.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, _, value = line.partition("=")
            values[key.strip()] = value.strip()

    def _resolve(name: str) -> str:
        value = os.environ.get(name) or values.get(name)
        if not value:
            raise SystemExit(
                f"openrouter-latchkey-proxy: missing {name} (set it in the environment "
                f"or in {_ENV_FILE})"
            )
        return value

    return (
        _resolve("LATCHKEY_GATEWAY").rstrip("/"),
        _resolve("LATCHKEY_GATEWAY_PASSWORD"),
        _resolve("LATCHKEY_GATEWAY_PERMISSIONS_OVERRIDE"),
    )


_GATEWAY, _GATEWAY_PASSWORD, _PERMISSIONS_OVERRIDE = _load_gateway_config()


class _RelayHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, format: str, *args: object) -> None:
        # Route access logs to stdout so supervisord captures them.
        sys.stdout.write("%s - %s\n" % (self.address_string(), format % args))
        sys.stdout.flush()

    def _upstream_url(self) -> str | None:
        """Map an incoming /v1/... path onto the gateway-proxied OpenRouter URL."""
        path = self.path
        if path.startswith("/v1/"):
            suffix = path[len("/v1") :]
        elif path.startswith("/api/v1/"):
            suffix = path[len("/api/v1") :]
        elif path == "/health":
            return None
        else:
            suffix = "/" + path.lstrip("/")
        return f"{_GATEWAY}/gateway/{_UPSTREAM_BASE}{suffix}"

    def _forwarded_request_headers(self) -> dict[str, str]:
        headers = {
            key: value
            for key, value in self.headers.items()
            if key.lower() not in _DROP_REQUEST_HEADERS
        }
        headers["X-Latchkey-Gateway-Password"] = _GATEWAY_PASSWORD
        headers["X-Latchkey-Gateway-Permissions-Override"] = _PERMISSIONS_OVERRIDE
        return headers

    def _relay(self, method: str) -> None:
        if self.path == "/health":
            self._send_plain(200, b'{"status": "ok"}', "application/json")
            return

        upstream_url = self._upstream_url()
        assert upstream_url is not None  # /health handled above

        body = None
        length = self.headers.get("Content-Length")
        if length is not None:
            body = self.rfile.read(int(length))

        request = urllib.request.Request(
            upstream_url,
            data=body,
            headers=self._forwarded_request_headers(),
            method=method,
        )
        try:
            upstream = urllib.request.urlopen(request)
        except urllib.error.HTTPError as error:
            # Pass upstream error responses through unchanged so pi sees the real
            # status and JSON error body.
            self._stream_response(error.code, error.headers.items(), error)
        except urllib.error.URLError as error:
            self._send_plain(
                502, f"upstream unreachable: {error.reason}".encode(), "text/plain"
            )
        else:
            self._stream_response(
                upstream.status, upstream.headers.items(), upstream
            )

    def _stream_response(self, status: int, header_items, source) -> None:
        self.send_response(status)
        for key, value in header_items:
            if key.lower() in _DROP_RESPONSE_HEADERS:
                continue
            self.send_header(key, value)
        # Stream with chunked transfer so SSE flushes token-by-token.
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()
        try:
            while True:
                chunk = source.read(4096)
                if not chunk:
                    break
                self.wfile.write(b"%X\r\n%s\r\n" % (len(chunk), chunk))
                self.wfile.flush()
            self.wfile.write(b"0\r\n\r\n")
            self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            source.close()

    def _send_plain(self, status: int, body: bytes, content_type: str) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        self._relay("GET")

    def do_POST(self) -> None:
        self._relay("POST")

    def do_DELETE(self) -> None:
        self._relay("DELETE")


def main() -> None:
    server = ThreadingHTTPServer(("127.0.0.1", _PORT), _RelayHandler)
    sys.stdout.write(
        f"openrouter-latchkey-proxy listening on 127.0.0.1:{_PORT} "
        f"-> {_GATEWAY}/gateway/{_UPSTREAM_BASE}\n"
    )
    sys.stdout.flush()
    server.serve_forever()


if __name__ == "__main__":
    main()
