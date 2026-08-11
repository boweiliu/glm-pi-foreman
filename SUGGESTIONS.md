# Suggested back-changes for the glm-pi-foreman inspiration

These came out of adopting the inspiration into a fresh mind. They aim to make
the next adoption smoother. Each is a separate commit on this branch
(`suggest-upstream/glm-pi-foreman`, based on the inspiration's own published
commit) so you can take any subset.

## 1. fix: install the pi CLI in the node22 env.d unit  (recommended — blocker)

Commit `fix: install the pi CLI in the node22 env.d unit`.

**Symptom:** on a freshly adopted mind, the first pi agent crashes at launch with
`Cannot find module /usr/local/lib/node_modules/@earendil-works/pi-coding-agent/dist/cli.js`.

**Cause:** `system/scripts/env.d/1150-node22-pi.sh` installs the `/usr/local/bin/pi`
wrapper but never installs pi. Its comment assumes the mngr_pi_coding plugin will
`npm install -g` pi on first agent creation, but:
- the plugin only installs when no `pi` binary is on PATH, and the wrapper is
  already there, so it skips; and
- even if it ran, the on-PATH npm is Node 20 while pi's `engines` require Node
  >= 22.19, so the install would fail.

So pi's CLI is never installed and the wrapper points at a missing file.

**Fix:** the unit now `npm install`s pi with Node 22's own npm to the
`/usr/local` prefix (idempotent; fast satisfied-check on the CLI entry point).
It removes the wrapper before the install (npm would otherwise refuse to
overwrite it), and the wrapper write now replaces rather than follows an
npm-created bin symlink.

## 2. fix: pi-console reports the real provider  (recommended — cosmetic)

Commit `fix: pi-console reports the real provider (openrouter, not huggingface)`.

`system/apps/pi_console/.../runner.py` hardcodes `"provider": "huggingface"` (and
a HuggingFace mention in the module docstring) — stale from before the
inspiration was republished on OpenRouter. Changed to `openrouter` to match the
manifest and the actual agent creation.

## 3. feat(optional): latchkey OpenRouter auth  (opt-in)

Commit `feat(optional): latchkey OpenRouter auth for the pi agent`.

An opt-in alternative to the "adopter pastes a raw `OPENROUTER_API_KEY`" flow
(the manifest's "No OpenRouter key ships" hole). It authenticates the pi agent
through the user's **latchkey** OpenRouter grant, so no raw key lives in the
agent — the adopter just approves a permission request; nothing to paste.

Pieces (all no-ops unless the adopter opts in):
- `system/services/openrouter_latchkey_proxy/proxy.py` — a stdlib relay
  (127.0.0.1:8085) that strips pi's `Authorization` header, injects the latchkey
  gateway headers, and forwards to OpenRouter (streams SSE). Needed because pi's
  OpenAI-compatible client always sends `Authorization`, and the gateway rejects
  a client-sent `Authorization` (it injects the real one server-side).
  supervisord program with `autostart=false`.
- `.../pi_extension/openrouter_latchkey.js` — repoints pi's built-in `openrouter`
  provider at the relay (`registerProvider("openrouter", {baseUrl})`), keeping
  pi's full model catalog.
- `system/scripts/env.d/1160-pi-openrouter-latchkey.sh` — installs the extension
  into `~/.pi/agent/extensions/` (which the plugin symlinks into every pi agent).
  **Gated** on `data/.secrets/latchkey_gateway.env`; absent that file it does
  nothing, so the default raw-key flow is untouched.

Caveat worth documenting for adopters who enable it: model calls then depend on
the latchkey gateway being reachable (the user's machine; the secondary/cloud
gateway may be unconfigured).

## Proposed manifest edits (not applied here — your worksheet to own)

- **How it works / Prerequisites:** note that `1150-node22-pi.sh` now installs
  the pi CLI itself (drop the "the plugin npm-installs pi" assumption).
- **Holes:** the "No OpenRouter key ships" hole can reference change #3 as an
  opt-in latchkey path. Consider adding a short "pi install is handled by the
  env.d unit" note so future adopters do not re-hit the missing-CLI crash.
