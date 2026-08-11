#!/usr/bin/env bash
# env.d unit (OPTIONAL): provision the pi extension that routes OpenRouter
# through the local latchkey relay (system/services/openrouter_latchkey_proxy).
#
# This is an OPT-IN alternative to the default "adopter pastes a raw
# OPENROUTER_API_KEY" flow. It authenticates the GLM-5.2 pi agent through the
# user's latchkey OpenRouter grant instead, so no raw key lives in the agent.
# The mechanism is a local relay (a supervisord service, autostart=false by
# default) plus this extension, which repoints pi's built-in "openrouter"
# provider at the relay. The mngr_pi_coding plugin symlinks
# ~/.pi/agent/extensions/ into every pi agent's per-agent config dir, so
# installing the extension once here applies it to all pi agents.
#
# Opt-in gate: this unit does nothing unless the latchkey gateway credentials
# file exists. To enable, request the openrouter-api / openrouter-inference
# latchkey permission, write LATCHKEY_GATEWAY, LATCHKEY_GATEWAY_PASSWORD, and
# LATCHKEY_GATEWAY_PERMISSIONS_OVERRIDE to data/.secrets/latchkey_gateway.env,
# and start the relay (`supervisorctl start openrouter-latchkey-proxy`). Raw-key
# adopters can ignore all of this.
#
# env.d contract: idempotent with a fast satisfied-check -- NO marker files.
set -euo pipefail

readonly REPO_ROOT="${ENV_CONVERGE_WORKSPACE_DIR:-/home/user/workspace}"
readonly _GATEWAY_ENV_FILE="${REPO_ROOT}/data/.secrets/latchkey_gateway.env"
readonly _SOURCE="${REPO_ROOT}/system/services/openrouter_latchkey_proxy/pi_extension/openrouter_latchkey.js"
# pi resolves its agent home from the invoking user's home dir (~/.pi/agent);
# agents run as this user, matching the plugin's Path.home() lookup.
readonly _PI_EXT_DIR="${HOME}/.pi/agent/extensions"
readonly _DEST="${_PI_EXT_DIR}/openrouter_latchkey.js"

_log() {
    printf '[env.d/pi-openrouter-latchkey] %s\n' "$*"
}

# Opt-in gate: without configured gateway credentials, leave the default raw-key
# flow untouched. If a stale extension was installed but latchkey is now
# unconfigured, remove it so pi falls back to the direct OpenRouter endpoint.
if [ ! -f "$_GATEWAY_ENV_FILE" ]; then
    if [ -f "$_DEST" ]; then
        _log "latchkey not configured; removing stale routing extension $_DEST"
        rm -f "$_DEST"
    else
        _log "latchkey not configured (no $_GATEWAY_ENV_FILE); skipping"
    fi
    exit 0
fi

if [ ! -f "$_SOURCE" ]; then
    _log "ERROR: extension source missing at $_SOURCE"
    exit 1
fi

# Fast satisfied-check: the installed extension already matches the source.
if [ -f "$_DEST" ] && cmp -s "$_SOURCE" "$_DEST"; then
    _log "extension already current at $_DEST, satisfied"
    exit 0
fi

_log "installing OpenRouter latchkey routing extension to $_DEST"
mkdir -p "$_PI_EXT_DIR"
cp "$_SOURCE" "$_DEST"
_log "converged"
