#!/usr/bin/env bash
# env.d unit: Node 22 for the `pi` coding agent (and the `/usr/local/bin/pi`
# wrapper that runs it under Node 22). The template image ships Node 20, but
# pi (@earendil-works/pi-coding-agent) requires Node >=22.19 -- on Node 20 it
# crashes at startup with a cryptic undici `markAsUncloneable` error. This unit
# installs a pinned Node 22 alongside the system Node (never replacing it, so
# other workspace tooling keeps Node 20), npm-installs the pi CLI under Node 22,
# and installs a `pi` wrapper on /usr/local/bin that execs that CLI under Node
# 22.
#
# Why this unit installs pi (rather than leaving it to the mngr_pi_coding
# plugin): the plugin runs `npm install -g` only when no `pi` binary is on PATH,
# but this unit's wrapper puts `pi` on PATH before any agent is created, so the
# plugin's install is skipped -- and even if it ran, the system npm is Node 20
# and pi's engines require Node >=22.19, so the install would fail. Provisioning
# pi here, with Node 22's own npm, is the reliable path.
#
# env.d contract: idempotent with a fast satisfied-check -- NO marker files.
# The converger re-runs every unit on every boot; a satisfied unit exits 0 in
# milliseconds, and version stability comes from the pins in this script (a
# re-run never silently changes versions -- only a pin bump, landed via
# update-self, does).
set -euo pipefail

readonly REPO_ROOT="${ENV_CONVERGE_WORKSPACE_DIR:-/home/user/workspace}"

readonly _NODE_VERSION="v22.23.2"
readonly _NODE_INSTALL_DIR="/opt/node22"
readonly _PI_WRAPPER="/usr/local/bin/pi"
# pi's npm package and the CLI entry point it installs under the /usr/local
# global prefix. The wrapper (below) execs this file under Node 22.
readonly _PI_NPM_PACKAGE="@earendil-works/pi-coding-agent"
readonly _NPM_GLOBAL_PREFIX="/usr/local"
readonly _PI_CLI_JS="/usr/local/lib/node_modules/@earendil-works/pi-coding-agent/dist/cli.js"

readonly _NODE_X64_URL="https://nodejs.org/dist/${_NODE_VERSION}/node-${_NODE_VERSION}-linux-x64.tar.gz"
readonly _NODE_X64_SHA256="b294a556e639d64338823920e5866c21c02741742d2e1529ee1a225c1ec9252a"
readonly _NODE_ARM64_URL="https://nodejs.org/dist/${_NODE_VERSION}/node-${_NODE_VERSION}-linux-arm64.tar.gz"
readonly _NODE_ARM64_SHA256="013b59cfd2819703a6f4a14ab891fc46fc2a4e3f5bcd92de3fb4929b43e35b30"

_log() {
    printf '[env.d/node22-pi] %s\n' "$*"
}

_arch_url_and_sha() {
    case "$(uname -m)" in
        x86_64)  printf '%s\n%s\n' "$_NODE_X64_URL"   "$_NODE_X64_SHA256" ;;
        aarch64) printf '%s\n%s\n' "$_NODE_ARM64_URL" "$_NODE_ARM64_SHA256" ;;
        *)
            _log "ERROR: unsupported arch $(uname -m)"
            exit 1
            ;;
    esac
}

_install_node22() {
    # Fast satisfied-check: the pinned Node 22 binary is present and reports the
    # pinned version. (Version stability comes from the pin above, not from
    # re-checking on every boot -- a satisfied node exits 0 in milliseconds.)
    if [ -x "$_NODE_INSTALL_DIR/bin/node" ] \
        && [ "$("$_NODE_INSTALL_DIR/bin/node" --version)" = "$_NODE_VERSION" ]; then
        _log "node ${_NODE_VERSION} already installed at $_NODE_INSTALL_DIR, satisfied"
        return 0
    fi

    _log "installing Node ${_NODE_VERSION} to $_NODE_INSTALL_DIR"
    local tmpdir
    tmpdir="$(mktemp -d)"
    # Clean up the temp dir on any exit path (error or success); unset the trap
    # once we've moved the install into place so it can't fire on a tmpdir that
    # is already gone. `:-` guards the unset case under `set -u`.
    trap 'rm -rf "${tmpdir:-}"' EXIT

    local url sha256 tarball
    mapfile -t _url_sha < <(_arch_url_and_sha)
    url="${_url_sha[0]}"
    sha256="${_url_sha[1]}"
    tarball="$tmpdir/node.tar.gz"

    if ! curl -fL --max-time 180 -o "$tarball" "$url"; then
        _log "ERROR: failed to download $url"
        exit 1
    fi
    local actual
    actual="$(sha256sum "$tarball" | awk '{print $1}')"
    if [ "$actual" != "$sha256" ]; then
        _log "ERROR: sha256 mismatch for $url (expected $sha256, got $actual)"
        exit 1
    fi
    _log "sha256 verified, extracting"
    tar -xzf "$tarball" -C "$tmpdir"
    rm -rf "$_NODE_INSTALL_DIR"
    mv "$tmpdir/node-${_NODE_VERSION}-linux-"* "$_NODE_INSTALL_DIR"
    rm -rf "$tmpdir"
    trap - EXIT
    _log "node ${_NODE_VERSION} installed at $_NODE_INSTALL_DIR"
}

_install_pi_cli() {
    # Fast satisfied-check: the CLI entry point is present (its version is pinned
    # only implicitly by npm's latest at first install; a pin bump is a separate
    # change). A present CLI exits in milliseconds without touching npm.
    if [ -f "$_PI_CLI_JS" ]; then
        _log "pi CLI already present at $_PI_CLI_JS, satisfied"
        return 0
    fi
    _log "installing $_PI_NPM_PACKAGE to $_NPM_GLOBAL_PREFIX (via Node 22 npm)"
    # A global npm install also creates its own /usr/local/bin/pi symlink (whose
    # shebang would run the CLI under the *default* node, i.e. Node 20, which pi
    # rejects). Remove any existing pi bin first; _install_pi_wrapper runs right
    # after and rewrites /usr/local/bin/pi as the Node 22 wrapper.
    rm -f "$_PI_WRAPPER"
    if ! "$_NODE_INSTALL_DIR/bin/npm" install -g --prefix "$_NPM_GLOBAL_PREFIX" "$_PI_NPM_PACKAGE" >/dev/null 2>&1; then
        _log "ERROR: npm install of $_PI_NPM_PACKAGE failed"
        exit 1
    fi
    _log "pi CLI installed at $_PI_CLI_JS"
}

_install_pi_wrapper() {
    # Fast satisfied-check: the wrapper exists and points at the pinned Node 22.
    # We rewrite it only if missing or out of date (e.g. the CLI path changed, or
    # a prior npm install left its own bin symlink here), so a re-run never
    # clobbers a wrapper that already matches.
    local expected
    expected="#!/bin/sh
# pi requires Node >=22.19; the system node is 20. Pin node22 for pi only.
# Created by system/scripts/env.d/1150-node22-pi.sh -- do not edit by hand.
exec ${_NODE_INSTALL_DIR}/bin/node \"${_PI_CLI_JS}\" \"\$@\"
"
    # `-f` (not `-L`) plus reading the content: an npm bin *symlink* fails the
    # regular-file test and gets replaced. $(...) strips trailing newlines on
    # both sides, so the comparison is robust to the heredoc's trailing newline.
    if [ -f "$_PI_WRAPPER" ] && [ ! -L "$_PI_WRAPPER" ] \
        && [ "$(cat "$_PI_WRAPPER")" = "$(printf '%s' "$expected")" ]; then
        _log "pi wrapper already correct at $_PI_WRAPPER, satisfied"
        return 0
    fi
    _log "writing pi wrapper to $_PI_WRAPPER"
    # Remove first so we replace an npm symlink rather than writing *through* it
    # into the CLI file it points at.
    rm -f "$_PI_WRAPPER"
    printf '%s' "$expected" > "$_PI_WRAPPER"
    chmod 0755 "$_PI_WRAPPER"
    _log "pi wrapper installed"
}

_install_node22
_install_pi_cli
_install_pi_wrapper
_log "converged"
