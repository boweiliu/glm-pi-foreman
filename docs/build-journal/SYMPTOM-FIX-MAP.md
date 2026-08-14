# Symptom → fix map (paper trail)

For every symptom, hole, or lesson in each `docs/build-journal/` entry, this
file records whether a **concrete artifact fix** (a script, a code path, a
config, or a shipped instruction) exists in the shipped tree, and the exact
`file:line` where it lives. Symptoms with only a journal narrative and no
shipped fix are marked **NO SHIPPED FIX** and explained.

The purpose is to make "described but not included" gaps grep-able: a hole
documented in the manifest must either point at a shipped artifact recorded
here, or be marked as a deliberate non-fix (a future-improvement, an upstream
ask, or a platform limitation outside this inspiration's scope).

Format per item:

```
- [F01-x] <symptom, one line>  (entry 01)
  - fix: <SHIPPED FIX file:line> | <NO SHIPPED FIX -- reason>
```

Convention: the shipped-tree paths are relative to the repo root of the
inspiration repo this file lives in.

---

## glm-pi-foreman

### Entry 01 -- Driving a GLM-5.2 pi agent through a real mngr web UI

- [F01-1] "Unknown agent type 'pi-coding'" -- source vendored ≠ plugin installed
  - fix: SHIPPED -- `pyproject.toml:49` (dep `imbue-mngr-pi-coding`), `pyproject.toml:92` (editable source mapping)
- [F01-2] Node 20 too old for pi -- cryptic undici crash
  - fix: SHIPPED -- `system/scripts/env.d/1150-node22-pi.sh:28` (`_NODE_INSTALL_DIR=/opt/node22`), `:99` `_install_pi_cli()`, `:113` (npm install pi under Node 22)
- [F01-3] GLM-5.2 insists it's "Claude, made by Anthropic"
  - fix: SHIPPED (doc) -- `inspiration-glm-pi-foreman.md:222` (Hole: cosmetic, session JSONL is source of truth)
- [F01-4] Built-in chat "0 successful agents" (UI's mngr had no pi plugin)
  - fix: NO SHIPPED FIX -- out of scope; the built-in chat is the `system_interface`, a separate inspiration surface. The foreman inspiration works around it (foreman is agent-agnostic), but the system_interface itself is untouched.
- [F01-5] Built-in chat is Claude-coupled (parses Claude session JSONL only)
  - fix: NO SHIPPED FIX -- out of scope; same as F01-4 (system_interface upstream). Future improvement in entry 01.
- [F01-6] Foreman transcript stall -- empty agent name from root-anchored path parsing
  - fix: SHIPPED -- `system/vendor/mngr/libs/mngr_foreman/imbue/mngr_foreman/static/app.js:23` (`appPath()` strips `<base>` prefix), used at `:588`, `:1644`
- [F01-7] Foreman click bounced out of the app -- absolute nav links
  - fix: SHIPPED -- `system/vendor/mngr/libs/mngr_foreman/imbue/mngr_foreman/static/app.js:28` (`withBase(p)`), applied at `:353` (card), `:374` (terminal), `:597`, `:1202`, `:1674` (back)
- [F01-8] HuggingFace 402 (credits depleted) -> switched to OpenRouter
  - fix: SHIPPED -- `inspiration-glm-pi-foreman.md:26-27` (manifest: provider openrouter, model z-ai/glm-5.2)
- [F01-9] `mngr list --format json` shape differs by entrypoint
  - fix: SHIPPED (doc) -- `inspiration-glm-pi-foreman.md:232` (Hole; pi-console handles both shapes)
- [F01-10] Cloning bowei-thoughts slow through the latchkey git proxy
  - fix: NO SHIPPED FIX -- operational (the author's clone workflow), not an adopter-facing defect.
- [F01-F1] Systemic proxy fix instead of per-app patches (future improvement)
  - fix: NO SHIPPED FIX -- out of scope; would live in `system_interface` (separate inspiration). Documented in entry 01 §8 only.
- [F01-F2] Node provisioning belongs in `mngr_pi_coding` (future improvement)
  - fix: NO SHIPPED FIX -- upstream ask (the plugin is vendored but not authored here). The env.d unit (`1150-node22-pi.sh`) is this inspiration's workaround.
- [F01-F3] Reuse mngr's common transcript in `system_interface` (future improvement)
  - fix: NO SHIPPED FIX -- out of scope (system_interface).
- [F01-F4] pi-console overlaps Foreman ("don't hand-build what a tool provides")
  - fix: SHIPPED (doc) -- `inspiration-glm-pi-foreman.md:226` (Hole: pi-console kept as polling fallback only)

### Entry 02 -- Publishing the inspiration + the shallow-clone push fix

- [F02-1] launch-task await timed out at 30min (worker had finished)
  - fix: NO SHIPPED FIX -- operational (publish-inspiration skill's await poller); not in this repo.
- [F02-2] uv run churned vendored mngr lockfile
  - fix: NO SHIPPED FIX -- operational (the rule "don't commit lockfile churn" is in CLAUDE.md; not a shipped artifact).
- [F02-3] shallow-clone push failure -- `did not receive expected object d60d913e`
  - fix: NO SHIPPED FIX in this repo -- the fix was submitted upstream as PR #399 to `imbue-ai/default-workspace-template`'s `publish-inspiration` skill (the publishing tool, not this inspiration). The workaround (fetch BASE_REF's full ancestry into a fresh bare repo) is not encoded as a script here because it belongs to the publishing flow, not the published snapshot.
- [F02-4] skill doc's §2 pre-check bash misleading (non-recursive ls-tree)
  - fix: NO SHIPPED FIX -- upstream `publish-inspiration` skill doc (PR target), not this repo.
- [F02-artifacts] the concrete artifacts this session shipped into the tree
  - fix: SHIPPED -- `system/scripts/env.d/1150-node22-pi.sh` (durability), `system/vendor/mngr/libs/mngr_foreman/imbue/mngr_foreman/static/app.js` (foreman + prefix fixes), `system/apps/pi_console/` (pi-console), `pyproject.toml:49,52,92,93,96` (wiring), `system/supervisord.conf:320` (pi-console), `:335` (foreman)
- [F02-F1] extract shallow-clone push logic into `scripts/push_snapshot.sh` (future improvement)
  - fix: NO SHIPPED FIX -- upstream `publish-inspiration` skill.
- [F02-F3] blobless-clone + sparse-checkout pattern as a documented tool (future improvement)
  - fix: NO SHIPPED FIX -- not encoded; operational pattern the author used.

### Entry 03 -- spawn-glm-pi script & session-doc follow-up

- [F03-1] the spawn recipe encoded as a script
  - fix: SHIPPED -- `system/scripts/spawn_glm_pi_agent.sh:78` (`--from "$WORKSPACE_ROOT"`), `:80` (`--yes --no-ensure-clean`)
- [F03-2] the spawn recipe encoded as a doc (`docs/spawn-glm-pi-agents.md`)
  - fix: NO SHIPPED FIX -- the how-to lives only in `docs/build-journal/03b-spawn-glm-pi-agents-howto.md` (the historical record). The shipped artifact is the script (`F03-1`); the doc is intentionally a journal entry, not a shipped guide. (The script's header comments are the in-tree guidance.)
- [F03-3] `mngr destroy` needs `--force` for a running agent
  - fix: SHIPPED (doc) -- `inspiration-glm-pi-foreman.md:237` (Hole)
- [F03-F1] `glm_pi` custom agent type in mngr config (future improvement)
  - fix: NO SHIPPED FIX -- future improvement; would reduce the script to `mngr create <name> glm_pi`. Not in this snapshot.
- [F03-F2] auto-name scan O(n) subprocess spawns (future improvement)
  - fix: NO SHIPPED FIX -- future polish; the shipped script still uses the loop.
- [F03-F3] pin the pi-coding plugin / pi CLI version (future improvement)
  - fix: NO SHIPPED FIX -- the env.d unit installs latest pi; version pin not in the script.

### Entry 03b -- Spawning glm-pi agents (the how-to)

- [F03b-1] the `uv run mngr` vs bare `mngr` footgun documented
  - fix: SHIPPED (doc) -- `inspiration-glm-pi-foreman.md:218` (Hole: use `uv run mngr`)

### Entry 04 -- Adoption: latchkey OpenRouter auth

- [F04-1] pi was never actually installed (env.d unit only wrote a wrapper)
  - fix: SHIPPED -- `system/scripts/env.d/1150-node22-pi.sh:99` (`_install_pi_cli()`), `:113` (npm install with Node 22's own npm to `/usr/local`)
- [F04-2] Gateway 400 on a stray `Authorization` -- pi always sends one, gateway rejects a second
  - fix: SHIPPED -- `system/services/openrouter_latchkey_proxy/proxy.py:50-52` (drops `Authorization` so the gateway's injected credential is the only one)
- [F04-3] uv run broke when the service dir was created (member glob needs pyproject)
  - fix: SHIPPED -- `pyproject.toml:75` (`exclude = ["system/apps/terminal", "system/services/openrouter_latchkey_proxy"]`)
- [F04-4] the opt-in relay itself (repoints pi's openrouter provider)
  - fix: SHIPPED -- `system/services/openrouter_latchkey_proxy/pi_extension/openrouter_latchkey.js:17` (`pi.registerProvider("openrouter", { baseUrl: RELAY_BASE_URL })`)
- [F04-5] the extension provisioned into every pi agent
  - fix: SHIPPED -- `system/scripts/env.d/1160-pi-openrouter-latchkey.sh:26-29` (installs extension from repo into `~/.pi/agent/extensions/`), gated on `latchkey_gateway.env`
- [F04-6] the relay gated off by default
  - fix: SHIPPED -- `system/supervisord.conf:357` (`[program:openrouter-latchkey-proxy]`), `:360` (`autostart=false`)
- [F04-7] gateway-reachable caveat for adopters who enable the latchkey path
  - fix: SHIPPED (doc) -- `inspiration-glm-pi-foreman.md:156` (caveat in Prerequisites)
- [F04-cosmetic] pi-console reported the wrong provider (huggingface, stale)
  - fix: SHIPPED -- `system/apps/pi_console/src/pi_console/runner.py:78` (`"provider": "openrouter"`)
- [F04-F1] don't hand-roll the relay if a maintained proxy fits (future improvement)
  - fix: NO SHIPPED FIX -- future consideration; the stdlib relay is the shipped artifact.
- [F04-F2] provision the extension from the repo, not `~` (future improvement)
  - fix: NO SHIPPED FIX -- the env.d unit still installs into `~/.pi/agent/extensions/`; the repo IS the source (`1160` copies from the repo), so the spirit is satisfied, but the install target is still `~`.
- [F04-F3] the pi-install fix belongs in the plugin, arguably (future improvement)
  - fix: NO SHIPPED FIX -- upstream ask (`mngr_pi_coding`); the env.d unit is this inspiration's workaround.

### Entry 05 -- "pi agents have no skills/docs" diagnosis

- [F05-1] the env.d unit's "plugin npm-installs pi" assumption was wrong on a fresh machine (invisible at publish time)
  - fix: SHIPPED -- `system/scripts/env.d/1150-node22-pi.sh:11-14` (comment explains why the unit installs pi itself), `:99` `_install_pi_cli()`. This IS the fix for the "no skills/docs" symptom -- the agent never started.
- [F05-2] the fix existed on `smoother-adoption` but was never shipped
  - fix: SHIPPED -- the `docs/build-journal` branch (this PR) merges `smoother-adoption` into `main`; see `inspiration-glm-pi-foreman.md:242` (v2 publication-history entry)
- [F05-3] ambiguous symptom language ("no skills" can mean crash or ignore-context)
  - fix: NO SHIPPED FIX -- diagnostic note, not a defect.
- [F05-F1] publish-time "is it bootable" check for env.d units (future improvement)
  - fix: NO SHIPPED FIX -- would live in the upstream `publish-inspiration` skill.
- [F05-F2] force-merge / republish gate on adoption-test branches (future improvement)
  - fix: NO SHIPPED FIX -- would live in `update-published-inspiration`.
- [F05-F3] reuse a node version manager instead of a pinned /opt/node22 (future improvement)
  - fix: NO SHIPPED FIX -- the env.d unit hand-rolls `/opt/node22` (still arch-limited to x64/arm64; documented Hole at `inspiration-glm-pi-foreman.md:200`).

### Entry 06 -- Skills fix and the one-button spawner app

- [F06-1] the skills-preload fix (create `--from` the workspace)
  - fix: SHIPPED -- `system/scripts/spawn_glm_pi_agent.sh:78` (`--from "$WORKSPACE_ROOT"`), `:80` (`--yes --no-ensure-clean`); documented at `inspiration-glm-pi-foreman.md:214` (Hole points at the shipped script)
- [F06-2] the one-button `glm-spawner` Flask app
  - fix: NO SHIPPED FIX -- journal 231 built it, but it's not in this inspiration (the script is the shipped artifact; the app is a UI convenience on top of it). Deliberate exclusion.
- [F06-3] global skill links don't work (pi treats user-level skills as disabled)
  - fix: SHIPPED (doc) -- `inspiration-glm-pi-foreman.md:209-213` (Hole: skills load from the worktree, not `~/.agents/skills`)
- [F06-4] uv workspace tripped on the new service dir (carried over from F04-3)
  - fix: SHIPPED -- `pyproject.toml:75` (exclude)
- [F06-F1] don't duplicate the naming logic (future improvement)
  - fix: NO SHIPPED FIX -- the script and any app re-implement `glm-pi-<n>`; future polish.
- [F06-F2] `mngr list --format json` is slow per call (future improvement)
  - fix: NO SHIPPED FIX -- the script still shells out; future polish.
- [F06-F3] global vs project skills (upstream ask)
  - fix: NO SHIPPED FIX -- upstream (pi maintainers).

---

## latchkey-dev-workbench

(this file is duplicated in the latchkey-dev-workbench repo with its own entries)
