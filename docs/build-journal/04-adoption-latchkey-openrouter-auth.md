---
source_repo: boweiliu/bowei-thoughts
source_path: working-sessions/215-glm-pi-foreman-latchkey-openrouter-adoption/session.md
pulled: verbatim
modifications: none
---

# 215 — glm-pi-foreman adoption: GLM-5.2 auth via Latchkey OpenRouter (+ upstream PR)

Date: 2026-08-10
Workspace: a fresh minds mind that adopted the `glm-pi-foreman` inspiration (merge path)
Repos touched: this mind's monorepo (`main`) and `github.com/boweiliu/glm-pi-foreman` (PR #1)

## 1. Original Ask & Evolution

- **Starting ask:** "use your skill to import this inspo `https://github.com/boweiliu/glm-pi-foreman`." A straight `use-inspiration` merge-path adoption.
- **Evolution, in four increments across the session:**
  1. Adopt the inspiration → it needs an `OPENROUTER_API_KEY`. Instead of pasting one: **"use latchkey to auth into openrouter."** This became the real body of work.
  2. When I hedged that a background agent can't cleanly hold my latchkey grant: **"why can't you make the glm-5.2 subagent pretend to be you and use your latchkey gateway perm token?"** — the operator's instinct was right and reframed the whole approach.
  3. After it worked: **"make a branch and suggest back-changes to the inspiration template to make it smoother next time."**
  4. Then: **"that is my repo actually, make a new branch there"** + **"and a PR."**
- Net shape: a one-line adoption turned into a real auth-architecture change (raw key → latchkey-gateway routing via a local relay), a latent-bug fix in the inspiration, and an upstream PR back to the operator's own repo.

## 2. Questions Asked & Answered

| Raised by | Question | Answer | How discovered |
|---|---|---|---|
| Me → user | Trust gate: pull unverified third-party code into the mind? | Yes. | `use-inspiration` §0 requires explicit consent before any fetch/merge. |
| Me | Does latchkey even support OpenRouter? | Yes, built-in service; a credential was already stored (`valid`) but no permission grant. | `latchkey services list` / `services info openrouter` + `permissions/self`. |
| Me → user | Grant OpenRouter inference to this agent? | Granted `openrouter-inference` + `openrouter-read`. | Permission request; verified a real `chat/completions` bills the user's key. |
| Me | Is the latchkey grant transferable to a long-lived background agent? | The grant is bound to **my** agent's `LATCHKEY_GATEWAY_PERMISSIONS_OVERRIDE` JWT — strip it and the same call returns `Request not permitted by the user`. | `env -u LATCHKEY_GATEWAY_PERMISSIONS_OVERRIDE latchkey curl …` → not permitted. |
| User → me | Can the agent just "pretend to be me" with that token? | Yes. The token is a **no-expiry** signed JWT whose payload is only a pointer to the operator's approved-permissions file. | Base64-decoded the JWT (`alg HS256`, payload `{permissionsConfig: /Users/bowei/.minds/latchkey/.../<id>.json}`, no `exp`). |
| Me | Can pi hit the latchkey gateway directly? | No. pi's OpenAI client always sends `Authorization`; the gateway injects its own and a client-sent `Authorization` collides → Cloudflare `400`. | Raw `curl` to the gateway with a stray `Authorization` → 400; without it → 200. |
| Me | Can pi be configured to route through a proxy? | Yes — `models.json` provider override (`baseUrl`/`headers`), and extensions auto-discovered from `~/.pi/agent/extensions/`. The built-in `openrouter` provider can be repointed by `baseUrl` alone, keeping its catalog. | Read pi's `dist/config.js`, `core/provider-composer.js`, `core/model-config.js`, `docs/custom-provider.md`, and the plugin's sync logic. |
| Me → user | Push branch + open PR on the inspiration repo? | It's the operator's own repo; granted `github-git-read/write` + `github-write-pulls`/`github-read-repos` for account `boweiliu`. | Permission requests; `api.github.com/repos/...` for the default branch. |

## 3. Thought Process & What I Did (think → do → observe → conclude)

1. **Adopt safely.** Think: unverified third-party code. Do: trust gate → fetch → merge in a throwaway `git worktree` → boot smoke-check → `--ff-only` land. Observe: clean merge (no conflicts); supervisor lib absent so the config check was skipped, not failed. Conclude: inspiration tree landed at repo root.
2. **Read the manifest.** Observe: GLM-5.2 pi agent on OpenRouter + Foreman + pi-console + Node-22 auto-provision; only prereq is `OPENROUTER_API_KEY`. Conclude: activation = get OpenRouter auth, run it against the user's account.
3. **Latchkey instead of a raw key.** Do: request `openrouter-inference`; verify a real completion. Observe: `z-ai/glm-5.2` responds, usage billed. Conclude: auth works — but *how* does a background agent use it?
4. **Find the real constraint.** Do: strip my override token and retry. Observe: `Request not permitted`. Conclude: the grant is my-agent-scoped; can't be handed to a standalone service unchanged.
5. **Operator's reframe.** Think: then embed *my* token. Do: decode the JWT. Observe: no expiry, just a pointer to the permissions file. Conclude: "pretend to be me" is durable enough; proceed.
6. **Prove pi can't hit the gateway directly.** Do: raw gateway `curl` with/without a client `Authorization`. Observe: with → 400, without → 200. Conclude: need something that sends **no** `Authorization` — a relay.
7. **Build the relay.** Do: a stdlib `http.server` proxy (`proxy.py`) that drops `Authorization`, adds the two `X-Latchkey-Gateway-*` headers, forwards to `<gateway>/gateway/https://openrouter.ai/api/v1`, and streams SSE. Test non-stream, SSE (35 chunks + `[DONE]`), and `/v1/models` (401 models). Conclude: relay is correct.
8. **Wire pi to it.** Do: a pi extension repointing the built-in `openrouter` provider `baseUrl` at the relay, in `~/.pi/agent/extensions/` (plugin symlinks it into every agent). Conclude: no `models.json` needed; pi keeps its GLM catalog.
9. **Hit the pi-install bug (see §5).** Fix by installing pi under Node 22's npm to `/usr/local`, then folding the fix + extension provisioning into env.d units so a reboot reproduces them.
10. **Verify like a user.** Do: one-shot `pi -p` (`HELLO-FROM-GLM`) and a full mngr agent (`17×23=391`, tagged `z-ai/glm-5.2`). Observe: pi-console and Foreman both list the agent. Conclude: activation done.
11. **Back-changes branch.** Do: worktree off the inspiration's *own* commit (`ecc946c6`), four clean commits, removed the worktree (branch persists) — never disturbing live `main`.
12. **Push + PR.** Do: request GitHub perms → push `smoother-adoption` via the git gateway → `POST /pulls`. Observe: PR #1 open.

## 4. Results Observed

- **Live GLM-5.2 coding agent**, authenticated end-to-end through latchkey, **no raw key in the workspace**:

| Check | Result |
|---|---|
| `latchkey curl` inference | `z-ai/glm-5.2` responds; usage billed to the user's key |
| Relay non-stream / SSE / models | `PONG`; 35 SSE chunks + `[DONE]`; 401-model catalog |
| `pi -p` one-shot | `HELLO-FROM-GLM` |
| mngr agent `glm-test` | WAITING → answers `17×23=391`, `model: z-ai/glm-5.2` |
| pi-console `/api/agents` | lists `glm-test` |
| Foreman `/` | HTTP 200 |

- **New/changed in this mind (`main`, commit `feat: route GLM-5.2 pi agent through latchkey OpenRouter grant`):**
  - `system/services/openrouter_latchkey_proxy/{proxy.py,README.md,pi_extension/openrouter_latchkey.js}` (relay, autostart=true here)
  - `system/scripts/env.d/1160-pi-openrouter-latchkey.sh` (provisions the extension)
  - `system/scripts/env.d/1150-node22-pi.sh` (now installs the pi CLI)
  - `system/supervisord.conf`, `pyproject.toml` (workspace exclude), manifest `Adaptation history`
  - `data/.secrets/latchkey_gateway.env` (gitignored; the three gateway values)
- **Upstream PR:** `github.com/boweiliu/glm-pi-foreman` **PR #1** (`smoother-adoption` → `main`), 4 commits: pi-CLI-install fix, pi-console provider-label fix, optional latchkey auth (opt-in, gated), `SUGGESTIONS.md`.

## 5. Hiccups

- **pi was never actually installed (the big one).** Agents crashed with `Cannot find module .../dist/cli.js`. The `1150` env.d unit installs a `/usr/local/bin/pi` *wrapper* but not pi; the mngr_pi_coding plugin skips its own `npm install` because the wrapper is already on PATH — and even if it ran, the system npm is Node 20 while pi's engines require Node ≥22.19, so it would fail. This is a latent bug that would hit **every** fresh adopter. Fixed by installing pi with Node 22's own npm to the `/usr/local` prefix and making the wrapper write replace (not follow) npm's bin symlink.
- **My first manual `npm install` went to the wrong prefix** (`/opt/node22/lib`), so the wrapper (which points at `/usr/local/lib`) still failed. Reinstalled with `--prefix /usr/local`.
- **Gateway 400 on a stray `Authorization`.** Cost me a detour before I realized the gateway injects its own `Authorization` and two collide — which is exactly *why* the relay (dropping the client header) is necessary rather than a pi-only config.
- **`uv run` broke** the moment I created the service dir: the workspace globs `system/services/*` as members needing a `pyproject.toml`. Fixed by excluding the stdlib-only relay (same as the `terminal` app).
- **Stale tmux pane** made a fixed agent still look broken; a `destroy`/recreate (plus deleting a leftover `mngr/glm-test` git branch) gave a clean WAITING agent.
- **Caveat, not a bug:** routing depends on the latchkey gateway being reachable (the operator's machine); the secondary/cloud gateway returned `exit 7` (unconfigured) at session time.

## 6. What's Next

- **Point `glm-test` at a real repo.** It runs against a `/tmp` scratch project; give it an actual codebase (and it'll survive reboots better).
- **Secondary/cloud gateway.** If configured, model calls survive the operator's machine going offline — worth wiring as a fallback in the relay.
- **Token refresh path.** If the OpenRouter grant is revoked or the permissions file moves, `data/.secrets/latchkey_gateway.env` needs a re-write; a tiny "refresh" script would make that one command.
- **PR follow-through.** Merge/trim PR #1 (operator may want just the two fixes, not the optional latchkey feature). Apply the proposed manifest edits to the inspiration worksheet.
- **Node-arch hole.** The Node-22 unit still pins sha256 for linux x64/arm64 only.

## 7. Reflections & Gut Feelings

- The best move of the session was the operator's, not mine: "make the subagent pretend to be you." I was over-weighting the fragility of embedding a session token; decoding the JWT (no expiry, just a file pointer) turned a hand-wavy "this is fragile" into a concrete, acceptable tradeoff. Lesson: when I catch myself hedging on durability, go *measure* the thing before presenting a fork.
- Reading pi's shipped `dist/` and `docs/` paid for itself many times over — the whole design (extension override, `authHeader`, the `getClientApiKey` "unused" path, the gateway-400 mechanics) came straight from the source rather than guesswork.
- The relay is the honest shape of the problem: latchkey deliberately hides the raw key, pi insists on sending `Authorization`, the gateway rejects a second one. A ~60-line stdlib proxy that strips one header and adds two is the smallest thing that squares that circle. It feels right, not hacky.
- Satisfying that the debugging surfaced a genuine upstream bug the operator will want regardless of latchkey — the adoption made the template better, which is the whole point of inspirations.

## 8. Future Improvements (TODOs to investigate next time)

- **Don't hand-roll the relay** if a maintained tiny reverse-proxy fits — but the stdlib version has zero deps and total control over header stripping, so weigh that before adding a dependency. TODO: check whether pi's own Cloudflare-AI-Gateway support (`cf-aig-authorization`, seen in `getClientApiKey`) could remove the relay entirely for gateways that authenticate via a header instead of injecting `Authorization`.
- **Provision the extension from the repo, not `~`.** It's committed and copied by an env.d unit — fine — but a cleaner path might be to teach the mngr_pi_coding plugin to also sync `models.json`/a providers file, removing the extension indirection. TODO: propose upstream if it recurs.
- **The pi-install fix belongs in the plugin, arguably**, not (only) the env.d unit: `ensure_cli_installed` should verify pi actually *runs* (not just that a `pi` binary exists) and install under a Node that satisfies pi's engines. TODO: raise with the mngr_pi_coding maintainers.
- **Reuse `github-sync` machinery** for the push instead of hand-driving the git gateway, if that skill already encapsulates the gateway headers. TODO: check whether it generalizes beyond the workspace's own origin.
