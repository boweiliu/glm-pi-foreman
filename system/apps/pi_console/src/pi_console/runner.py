"""Chat console to drive mngr pi-coding agents (e.g. glm-pi on GLM-5.2 via HuggingFace).

The built-in workspace UI sends messages through a separate mngr install that
does not have the ``pi-coding`` plugin, so it cannot deliver to pi agents. This
app shells out to the *workspace* mngr (``.venv/bin/mngr``), which does have the
plugin, so messaging and transcripts work for pi agents.

Served synchronously by the threaded Werkzeug server. The system_interface proxy
at ``/service/pi-console/`` handles prefixing, so the app serves at ``/``.
"""

import json
import os
import subprocess
from pathlib import Path

from flask import Flask, Response, jsonify, request
from werkzeug.serving import run_simple

DATA_DIR = Path(os.environ.get("PI_CONSOLE_DATA_DIR", "data/.apps/pi-console"))
PORT = int(os.environ.get("PI_CONSOLE_PORT", "8082"))

# The repo root is where the supervisord service runs (directory=/home/user/workspace).
# The workspace mngr binary there carries the pi-coding plugin.
REPO_ROOT = Path(os.environ.get("PI_CONSOLE_REPO_ROOT", os.getcwd()))
_VENV_MNGR = REPO_ROOT / ".venv" / "bin" / "mngr"
MNGR_BIN = str(_VENV_MNGR) if _VENV_MNGR.exists() else "mngr"

_ASSETS = Path(__file__).parent / "assets"

app = Flask("pi_console", static_folder=None)


def _run_mngr(args: list[str], timeout: float) -> subprocess.CompletedProcess[str]:
    """Run the workspace mngr with the given args from the repo root."""
    return subprocess.run(
        [MNGR_BIN, *args],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        timeout=timeout,
    )


@app.route("/")
def index() -> Response:
    return Response((_ASSETS / "index.html").read_text(), mimetype="text/html")


@app.route("/health")
def health() -> Response:
    return Response('{"status": "ok"}', mimetype="application/json")


@app.route("/api/agents")
def api_agents() -> Response:
    """List pi-coding agents with their live state (for the picker + ribbon)."""
    try:
        proc = _run_mngr(["list", "--format", "json"], timeout=30)
        if proc.returncode != 0:
            return jsonify({"agents": [], "error": proc.stderr.strip()}), 502
        parsed = json.loads(proc.stdout)
        rows = parsed["agents"] if isinstance(parsed, dict) else parsed
    except (subprocess.TimeoutExpired, json.JSONDecodeError, KeyError, OSError) as exc:
        return jsonify({"agents": [], "error": str(exc)}), 502

    agents = []
    for row in rows:
        if row.get("type") != "pi-coding":
            continue
        agents.append(
            {
                "name": row.get("name"),
                "state": row.get("state"),
                # These are the config this console was built around; the transcript
                # carries the authoritative per-message model.
                "model": "GLM-5.2",
                "provider": "huggingface",
            }
        )
    return jsonify({"agents": agents})


@app.route("/api/transcript")
def api_transcript() -> Response:
    """Return the agent's transcript as a list of events."""
    agent = request.args.get("agent", "").strip()
    if not agent:
        return jsonify({"events": [], "error": "no agent specified"}), 400
    try:
        proc = _run_mngr(
            ["transcript", agent, "--format", "json", "--tail", "300"], timeout=30
        )
        if proc.returncode != 0:
            return jsonify({"events": [], "error": proc.stderr.strip()}), 502
        events = json.loads(proc.stdout) if proc.stdout.strip() else []
    except (subprocess.TimeoutExpired, json.JSONDecodeError, OSError) as exc:
        return jsonify({"events": [], "error": str(exc)}), 502
    return jsonify({"events": events})


@app.route("/api/send", methods=["POST"])
def api_send() -> Response:
    """Deliver a message to the agent via the workspace mngr."""
    body = request.get_json(silent=True) or {}
    agent = str(body.get("agent", "")).strip()
    message = str(body.get("message", "")).strip()
    if not agent or not message:
        return jsonify({"ok": False, "error": "agent and message are required"}), 400
    try:
        proc = _run_mngr(["message", agent, "-m", message], timeout=90)
    except (subprocess.TimeoutExpired, OSError) as exc:
        return jsonify({"ok": False, "error": str(exc)}), 502
    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout or "").strip().splitlines()
        return jsonify({"ok": False, "error": detail[-1] if detail else "send failed"}), 502
    return jsonify({"ok": True})


def main() -> None:
    run_simple(
        "127.0.0.1", PORT, app, threaded=True, use_reloader=False, use_debugger=False
    )


if __name__ == "__main__":
    main()
