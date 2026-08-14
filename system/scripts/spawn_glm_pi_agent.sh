#!/usr/bin/env bash
# Spawn a new glm-pi coding agent under mngr, with the workspace's skills loaded.
#
# A "glm-pi agent" is a mngr `pi-coding` agent running the Pi coding harness
# against z-ai/glm-5.2 over OpenRouter. This script encodes the exact
# incantation that works on this box so you don't have to remember it (the
# provider, the model id, which `mngr` binary to use, or where the OpenRouter
# key lives).
#
# Why this script exists (the skills-preload fix): pi scans `.agents/skills/`
# from the cwd up to the git root, but ONLY for a *trusted* project, and
# user-level / global skills are disabled by default. So an agent created from
# a `/tmp` scratch repo starts with 0 skills; one created `--from` the workspace
# loads all of them. This script always creates `--from` the workspace root so
# the Minds skills preload. (See the inspiration's Holes section on
# "pi skills load from the agent's own worktree" and docs/build-journal/06.)
#
# Auth: two paths, auto-selected.
#   - If data/.secrets/openrouter.env exists (or OPENROUTER_API_KEY is already
#     set), the raw-key flow is used: the key is exported and passed to the
#     agent with --pass-env.
#   - Otherwise, the opt-in latchkey relay path is assumed: a harmless
#     placeholder OPENROUTER_API_KEY is passed (pi's provider check needs a
#     non-empty value) and the local openrouter-latchkey-proxy + a pi extension
#     supply the real credential at call time. This needs the latchkey gateway
#     reachable (your machine online). See
#     system/services/openrouter_latchkey_proxy/README.md.
#
# Usage:
#   system/scripts/spawn_glm_pi_agent.sh <agent-name>
#   system/scripts/spawn_glm_pi_agent.sh glm-pi5            # explicit name
#   system/scripts/spawn_glm_pi_agent.sh                    # auto-name (glm-pi-<n>)
#
# Notes:
# - Uses `uv run mngr` (NOT the bare `mngr` on PATH). The bare mngr does not
#   load the pi_coding plugin and rejects `pi-coding` as an unknown type.
# - `--no-connect` leaves the agent detached; it shows up in `mngr list` and
#   foreman within ~10s.
set -euo pipefail

# Resolve the workspace root: this script lives in system/scripts/.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

cd "$WORKSPACE_ROOT"

# Agent name: positional arg, or auto-pick the next free glm-pi-<n>. Matches
# both the glm-pi-2 (dash) and glm-pi3 (no dash) styles when counting.
if [ "$#" -ge 1 ]; then
  NAME="$1"
else
  N=2
  while uv run mngr list 2>/dev/null | grep -qE "^glm-pi-?$N\b"; do
    N=$((N + 1))
  done
  NAME="glm-pi-$N"
fi

# Auth: prefer a raw key from data/.secrets/openrouter.env; otherwise fall back
# to the latchkey-relay placeholder (the relay + pi extension supply real auth).
if [ -z "${OPENROUTER_API_KEY:-}" ]; then
  SECRETS_FILE="$WORKSPACE_ROOT/data/.secrets/openrouter.env"
  if [ -f "$SECRETS_FILE" ]; then
    # shellcheck disable=SC1090
    set -a; . "$SECRETS_FILE"; set +a
  fi
fi
if [ -z "${OPENROUTER_API_KEY:-}" ]; then
  # No raw key -> assume this mind routes through the latchkey relay; the value
  # is a placeholder the relay discards.
  OPENROUTER_API_KEY="relay-local-unused"
  echo "note: no raw openrouter.env; authenticating via the latchkey relay."
fi
export OPENROUTER_API_KEY

echo "Spawning glm-pi agent: $NAME (created --from $WORKSPACE_ROOT so skills load)"
uv run mngr create "$NAME" pi-coding \
  --from "$WORKSPACE_ROOT" \
  --no-ensure-clean \
  --pass-env OPENROUTER_API_KEY \
  --yes \
  --no-connect \
  -- --provider openrouter --model z-ai/glm-5.2

echo
echo "Done. Status:"
uv run mngr list | grep -E "NAME|$NAME" || uv run mngr list
echo
echo "It will appear in foreman within ~10s."
