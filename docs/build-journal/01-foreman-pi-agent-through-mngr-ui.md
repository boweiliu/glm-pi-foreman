---
source_repo: boweiliu/bowei-thoughts
source_path: working-sessions/213-glm-pi-foreman-mngr-ui/SESSION_SUMMARY.md
pulled: verbatim
modifications: none
---

# Session: Driving a GLM-5.2 "pi" agent through a real mngr web UI

_Date: 2026-08-10_

## 1. Original Ask & Evolution

The starting ask was small and exploratory: **"Can you pull up the main mngr repo? I heard there's a branch on mngr-private with pi and codex support — can we merge it in here?"**

It evolved a long way from there:

- **Merge investigation → "it's already here."** The pi and codex plugin *source* was already vendored (and on the mirror's `main`); the real gap was that the plugins were never *installed* into the running mngr.
- **→ Stand up a live agent.** "Start a pi agent using GLM 5.2." Provider bounced: OpenRouter → HuggingFace-via-latchkey → back to OpenRouter (HF credits ran out).
- **→ Give me a UI to drive it.** The built-in chat couldn't talk to a pi agent, so first I built a small custom console, then the ask sharpened to **"I want a glm-pi chat tab in a real mngr-like UI"**, which led to adopting Minh's `foreman` web-UI PR and making it work behind the workspace tab proxy.
- **Side quests along the way:** write a how-to doc into an rqlite store; capture a "table vs chits" TODO for the agent (later completed); stash the OpenRouter key in a gitignored file.
- **Final ask:** this write-up, pushed to `bowei-thoughts`.

## 2. Questions Asked & Answered

| Who | Question | Answer | How discovered |
|---|---|---|---|
| Operator | Is there a pi+codex branch to merge? | Already vendored & on `main`; only the plugin install was missing | Blobless clone of `imbue-ai/mngr`, `git ls-remote`, dir diff vs vendored copy |
| Operator | Are you *sure* foreman was a recent PR? Check open PRs. | Yes — it's Minh's **open PR #2543** (`minh/foreman-plugin`) | GitHub public API `/repos/imbue-ai/mngr/pulls` |
| Operator | "How did you get from screenshot #1 to #2?" | I cheated with a direct URL load — never clicked the card | Re-ran the flow with an actual click → reproduced the bounce-out bug |
| Operator | Did you write the TODO.md? | Yes: `data/pi_agent_todo.md` | — |
| Me → me | Which model *actually* served the reply? (it claimed to be Claude) | GLM-5.2 via the intended provider; the model just misidentifies itself | pi session JSONL records authoritative `provider`/`model` |
| Me → me | Why does the built-in chat fail for pi? | It's Claude-only: parses Claude session JSONL | Read `session_parser.py` / `session_watcher.py` |

## 3. Thought Process & What I Did

Chronological in the order I observed things (not always the real-world order):

1. **Confirm the merge premise.** Cloned the public mirror, compared it to the vendored `system/vendor/mngr`. Found `mngr_codex` / `mngr_pi_coding` present and ~matching `main`. Concluded: nothing to merge; it's already here.
2. **Try to create a pi agent → "Unknown agent type 'pi-coding'."** The plugins weren't registered in the runtime venv (only `claude`). Added `imbue-mngr-pi-coding` to the root `pyproject.toml` + `[tool.uv.sources]`, `uv sync --all-packages`. Entry point `pi_coding` appeared.
3. **pi crashed on Node 20** (`undici: webidl.util.markAsUncloneable is not a function`). pi needs Node ≥22.19; the box ships 20.19 and apt had nothing newer. Installed Node 22 to `/opt/node22` and made `/usr/local/bin/pi` a wrapper that runs pi under Node 22 only (left the system `node` alone).
4. **Wire a provider.** First path: register a `huggingface` provider via a pi *extension* pointing at the **latchkey gateway** (`<gateway>/gateway/https://router.huggingface.co/v1`), so the HF token is injected server-side and never lands in the agent. Verified with a raw gateway curl (and confirmed latchkey overrides a dummy `Authorization` header).
5. **Create `glm-pi`** on HF via latchkey; confirmed by the pi session log (`provider=huggingface`, `model=zai-org/GLM-5.2`).
6. **Wrote a how-to doc** and uploaded it into a Flask-fronted **rqlite** `docs` table (created the table + inserted a row with metadata).
7. **UI attempt #1.** The built-in desktop chat returned "0 successful agents" for glm-pi. Root cause: the system_interface uses a *different* mngr (its tool env) lacking the pi plugin. Built a small **`pi-console`** Flask app that polls the working venv mngr — works through the tab proxy.
8. **UI attempt #2.** Checked open PRs → found **foreman** (PR #2543). Vendored + installed it, ran it as a supervisord service. Discovered the built-in chat is Claude-only, so foreman (agent-agnostic) is the right vehicle.
9. **Fix foreman behind the proxy — round 1.** The live transcript stalled. First guess (SSE buffering) was wrong; the real bug was **path parsing**: foreman reads the agent name from `location.pathname` with a root-anchored regex, which yields an empty name behind the `/service/foreman/` prefix → `/api/agents//transcript` (404). Added an `appPath()` that strips the injected `<base>` prefix.
10. **Model went dark (402).** The terminal surfaced `HTTP 402 "depleted your monthly included credits"` from HuggingFace. Switched `glm-pi` to **OpenRouter** using the operator's key (recreated the agent; native pi `openrouter` provider, model `z-ai/glm-5.2`). Verified a real reply.
11. **Fix foreman behind the proxy — round 2.** Operator asked "how'd you get from #1 to #2?" — exposing that I'd navigated by URL, not by clicking. A real click on the agent card navigated to the **workspace root**, bouncing out of foreman: the card's `href` was an absolute `/a/<name>`, and the proxy's service worker rewrites `fetch`/asset requests but **not** anchor navigations. Added `withBase()` and prefixed the navigation links (card, terminal links, back).
12. **Verified end-to-end by clicking through**, took screenshots, saved the OpenRouter key to `data/.secrets/openrouter.env` (gitignored), and wrote this summary.

## 4. Results Observed

| Thing | State |
|---|---|
| `glm-pi` agent | Running on **OpenRouter**, `z-ai/glm-5.2`; replies + tool use both work |
| foreman tab (Minh PR #2543) | Agent list, chat, send, and per-agent pi **terminal** all work behind the `/service/foreman/` proxy after the two fixes |
| `pi-console` app | Works (polling-based chat); now somewhat redundant with foreman |
| rqlite `docs` table | Row id 1 = the how-to doc + metadata (title, model, provider, tags, timestamps) |
| `github-repos` table "chits → columns" TODO | **Done** — promoted stars/visibility/language/fork/openhost to real columns (commits `8805591d`, `feb63420`) |
| Verified model routing | pi session JSONL confirms provider/model, independent of the model's own (wrong) self-ID |

## 5. Hiccups

- **"Unknown agent type 'pi-coding'."** Source vendored ≠ plugin installed. Fixed via pyproject + `uv sync`.
- **Node 20 too old for pi** — cryptic `undici` crash. Installed Node 22 + pi wrapper.
- **GLM-5.2 insists it's "Claude, made by Anthropic."** Cosmetic; the session log is the source of truth.
- **Built-in chat "0 successful agents"** — the UI's mngr had no pi plugin.
- **Built-in chat is Claude-coupled** — parses Claude session JSONL, so a pi agent can't render there without core work.
- **Foreman red herring:** the transcript stall looked like proxy SSE buffering; it was actually an empty agent name from root-anchored path parsing.
- **Foreman click bounced out of the app** — absolute nav links not rewritten by the service worker.
- **HuggingFace 402 (credits depleted)** mid-session → switched to OpenRouter.
- **`mngr list --format json` shape** differs (`{"agents":[…]}` vs a bare list) depending on the mngr entrypoint — broke the console until handled.
- **Cloning `bowei-thoughts` is slow** through the latchkey git proxy (needed a shallow, backgrounded clone).

## 6. What's Next

- **Commit the workspace changes** — foreman fixes, the pi-coding plugin add, the OpenRouter switch, `pi-console` — all still uncommitted.
- **Durability:** bake Node 22, the pi wrapper, and the OpenRouter key into bootstrap so a container rebuild doesn't lose them.
- **Upstream (see also §8):** foreman prefix fixes → PR #2543; a Node-version check in `mngr_pi_coding`; ship pi/codex plugins in the workspace template; consider non-claude chat rendering in `system_interface`.
- **Retire `pi-console`** now that foreman covers the same ground, unless the lightweight polling view is worth keeping.

## 7. Reflections & Gut Feelings

- The **latchkey "inject creds at the gateway" pattern** is genuinely nice — the agent drives a frontier model with zero secret material on disk. Worth reusing.
- I **over-invested before confirming direction** a couple of times (built a bespoke console; stood up foreman before checking whether native chat could ever work). The saving grace: native chat is Claude-only, so foreman really was the right answer — but I got there by luck as much as reasoning.
- The **most important lesson** was the click-through bug: I verified with `goto()` instead of a real click and declared victory; the operator's simple "how did you get from #1 to #2?" found the actual defect. Test the **user's gesture**, not a convenient proxy for it.
- Recurring root cause: **foreman assumes it's served at `/`.** Every symptom traced back to that one wrong assumption meeting a path-prefixing proxy.
- Overall vibe: a satisfying archaeology-then-plumbing session. Lots of "the thing already exists, it's just not wired up," and a few genuinely sharp bugs at the frontend/proxy boundary.

## 8. Future Improvements (TODOs to investigate next time)

- **Systemic proxy fix instead of per-app patches.** I patched foreman's URL/path handling by hand. The cleaner fix is in the `system_interface` proxy: it already injects a **WebSocket shim** — it should also inject a small shim that (a) prefixes `fetch`/`EventSource` absolute paths and (b) rewrites absolute anchor navigations, so *any* root-assuming app works behind `/service/<name>/` with **no per-app changes**. Investigate generalizing this.
- **Node provisioning belongs in `mngr_pi_coding`.** Its `HasAutoInstallMixin` installs pi but not a compatible Node. It should verify/provision Node ≥22.19 (or fail with a clear message) rather than letting pi crash at runtime.
- **Reuse mngr's common transcript in `system_interface`.** Rather than a bespoke pi UI, the built-in chat could render non-claude agents from `mngr transcript` (the common, agent-agnostic format) — one code path for all agent types.
- **Don't hand-build what a tool provides.** `pi-console` re-implemented list+transcript+send that foreman already does; checking existing PRs *first* would have saved a build.
- **A reusable base-path helper for vendored frontends** (the `FBASE`/`appPath`/`withBase` trio) so the next root-assuming tool is a two-line change, not an investigation.
