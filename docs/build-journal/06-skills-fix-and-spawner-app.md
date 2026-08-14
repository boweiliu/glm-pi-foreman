---
source_repo: boweiliu/bowei-thoughts
source_path: working-sessions/231-glm-pi-skills-fix-and-spawner-app/session.md
pulled: verbatim
modifications: none
---

# 231 — GLM-pi skills diagnosis, resilient spawner, and a one-button spawner app

Date: 2026-08-12 (continues session 215; same mind, adopted from `glm-pi-foreman`)
Repos touched: this mind's monorepo (`main`), read-only look at `boweiliu/minds-workspace-sync`

This session picks up where 215 left off (adopting glm-pi-foreman + routing GLM-5.2
auth through the latchkey relay). Everything here is downstream of that setup.

## 1. Original Ask & Evolution

- **Starting ask:** "the pi glm inside foreman doesn't seem to have the updated
  skills loaded, compared to the last time we did this where the pi agent DOES
  load in everything. Find the private boweiliu repo where we did that and see
  what happened that should have been pulled into the inspo but was not."
- **Evolution:**
  1. Diagnose the missing skills -> find the origin repo -> determine nothing was
     actually dropped; it's a *how-the-agent-is-created* effect.
  2. "make a new pi-glm agent in foreman and fix it" -> recreate it sourced from
     the workspace so it loads skills.
  3. Mid-way, the agent stopped responding ("pi did not start a turn within
     16s") -> diagnose: the latchkey gateway (the link to the operator's machine)
     was offline.
  4. "pull spawn_glm_pi_agent.sh from bowei-thoughts, run it here, adapt it" ->
     adapt the origin's raw-key spawner to this mind's latchkey-relay auth.
  5. "give me a tiny html app with a button that spawns a new autoincr pi-glm
     agent, open it in this layout" -> build the `glm-spawner` app.
  6. "make the design much more minimal so it fits 1800x100 — main thing, can I
     click the button" -> collapse it to a single top bar.

## 2. Questions Asked & Answered

| Raised by | Question | Answer | How discovered |
|---|---|---|---|
| Me | Where's the origin workspace on GitHub? | `boweiliu/minds-workspace-sync` (private). | It's the only private repo with both `system/apps/github_repos` AND `system/apps/pi_console`; found by listing repos + probing trees via the GitHub API. |
| Me | Did the origin have a skills-loading mechanism the inspiration dropped? | No. `mngr_pi_coding/plugin.py` is byte-identical, `.agents/skills` is tracked in both, env.d is equivalent, `overlay-paths.json` is empty. | Fetched the origin's files via the GitHub contents API and diffed against this mind. |
| Me | Then how does pi load skills at all? | pi scans `.agents/skills` from cwd up to the git repo root, **only when the project is trusted**; global `~/.agents/skills` / `~/.pi/agent/skills` don't auto-load (user skills default disabled). | Read pi's shipped `dist/core/package-manager.js`, `skills.js`, `trust-manager.js`; then tested empirically. |
| Me | Why did *my* foreman agent have no skills? | It was created `--from` a throwaway `/tmp` scratch repo (no `.agents/skills` in its worktree). The origin's agent was created from the workspace. | Ran pi from the workspace root -> 35 skills; from the scratch dir -> 0. |
| Me → user | Did the agent crash? | No — it was healthy and `WAITING`; the model calls 502'd because the latchkey gateway (`127.0.0.1:1989`, tunnel to the operator's machine) was refusing connections. | tmux pane showed `502 upstream unreachable: Connection refused`; direct gateway curl returned `http_code=000`. |
| Me | Can the button return the new agent's name instantly (creation takes minutes)? | Yes — compute the next free `glm-pi-<n>` in the endpoint, launch the script detached, return the name immediately. | Designed the `/api/spawn` handler around `subprocess.Popen(..., start_new_session=True)`. |

## 3. Thought Process & What I Did (think → do → observe → conclude)

1. **Find the origin.** Think: skills load in the origin, not here — compare repos. Do:
   list the operator's private repos (needed a broader `github-read-all` grant), probe
   candidate trees. Observe: `minds-workspace-sync` uniquely has both the github-repos
   and pi-console apps. Conclude: that's the origin.
2. **Diff the pi setup.** Do: pull the origin's `mngr_pi_coding/plugin.py`, env.d units,
   `overlay-paths.json`. Observe: plugin identical; `.agents/skills` tracked in both;
   overlay empty. Conclude: nothing skills-related was dropped.
3. **Read pi's own skill loader.** Do: grep `dist/` for skill discovery. Observe: skills
   come from `.agents/skills` walked cwd→git-root, gated on project trust; user/global
   dirs are disabled by default. Conclude: loading depends on the *agent's worktree*.
4. **Test it.** Do: run pi from the workspace root (`--approve`); then from `/tmp/glm-scratch`.
   Observe: 35 skills vs 0. Do: link workspace skills into `~/.agents/skills` and
   `~/.pi/agent/skills`, retest from scratch. Observe: still 0 (user skills disabled).
   Conclude: the fix is to source the agent from the workspace, not a global link.
5. **Recreate the agent.** Do: `mngr create glm-pi --from /home/user/workspace --yes`.
   Observe: startup banner lists all 35 skills + both extensions. Conclude: fixed. Remove
   the stale scratch-sourced agents.
6. **Gateway incident.** Do (later): user reports "no turn in 16s". Capture pane -> 502s.
   Curl the gateway -> `000`. Conclude: the operator's machine/gateway is offline; agent
   and relay are fine; nothing to fix server-side.
7. **Adapt the spawner.** Do: shallow-clone bowei-thoughts, read `spawn_glm_pi_agent.sh`.
   Observe: it assumes a raw `openrouter.env` and lives in `system/scripts/`. Adapt: fall
   back to the relay placeholder key when no raw key exists; create `--from` the workspace
   with `--yes`/`--no-ensure-clean` so skills load. Run it -> `glm-pi-2`, 35 skills.
8. **Build the app.** Do: scaffold `glm-spawner` (Flask), a button POSTing `/api/spawn`
   (next name + detached script launch) plus `/api/agents` polling. Verify: clicking it
   spawned `glm-pi-3`, which appeared live. Open in the desktop layout.
9. **Minimize.** Do: collapse the card into one horizontal bar, button pinned top-left,
   agents as inline chips that scroll sideways. Verify at 1800x100: button at (10,8),
   fully on-screen and clickable.

## 4. Results Observed

| Thing | State |
|---|---|
| Root cause of "no skills" | Agent was sourced from a scratch repo; nothing dropped from the inspiration |
| Origin repo | `boweiliu/minds-workspace-sync` (private) — pi plugin byte-identical to this mind |
| `glm-pi` (recreated, `--from` workspace) | Startup banner: **35 skills** + `mngr_pi_lifecycle.ts`, `openrouter_latchkey.js` |
| `spawn_glm_pi_agent.sh` (adapted) | Committed at `system/scripts/`; spawns skill-loaded, relay-authed agents |
| `glm-spawner` app | Tab at `/service/glm-spawner/`; one button → next `glm-pi-<n>`, live agent list |
| Minimal layout | Verified button clickable at 1800×100 |
| Gateway incident | Diagnosed (operator machine offline); recovered on its own when the machine came back |
| Live pi agents | `glm-pi`, `glm-pi-2`, `glm-pi-3` (all WAITING) |

## 5. Hiccups

- **The "bug" wasn't a bug.** I expected a dropped file; the truth was subtler — pi loads
  `.agents/skills` only from the agent's own worktree (trusted), so a scratch-sourced agent
  has none. Took reading pi's shipped loader + A/B testing to be sure.
- **Global skill links don't work.** Linking the workspace skills into `~/.agents/skills`
  and `~/.pi/agent/skills` loaded nothing — pi treats user-level skills as disabled by
  default. Dead end; the worktree source is the real lever.
- **`/user/repos` denied.** Listing repos needed `github-read-all`; the narrower
  `github-read-repos` only covers reading known repos, not listing.
- **Gateway offline mid-session.** The exact latchkey tradeoff from 215 bit: model calls
  502'd because the operator's machine (which hosts the gateway) was offline. Both the
  primary (`:1989`) and "secondary" (`:1990`) are tunnels to that machine, so there's no
  real cloud fallback.
- **uv workspace tripped on a new dir.** (Carried over) `system/services/*` is a member
  glob; a non-package dir under it breaks `uv run` until excluded.

## 6. What's Next

- **Durable skills for arbitrary-project agents.** Today skills load only when the agent
  is sourced from the workspace. To give a pi agent working on *another* repo the Minds
  skills too, teach `mngr_pi_coding` to seed the workspace `.agents/skills` into each
  agent's worktree (or ship a committed pi settings that enables the global skills). This
  is the real upstream-worthy fix and belongs on the `smoother-adoption` branch.
- **Gateway resilience.** A raw OpenRouter key in the agent removes the machine-online
  dependency entirely (the 215 tradeoff). Offer as an opt-in.
- **Harden `glm-spawner`.** It's committed but not through the background harden pass yet.

## 7. Reflections & Gut Feelings

- Satisfying negative result: proving *nothing was dropped* took more rigor than a fix
  would have. Reading the tool's own source (pi's `dist/`) beat guessing every time this
  session — the skill loader, the trust gate, the disabled-by-default user skills all came
  straight from the code.
- The A/B test (workspace root vs scratch dir → 35 vs 0 skills) was the moment it clicked.
  When a mechanism is murky, construct the minimal experiment that isolates the one
  variable.
- The spawner app is the nicest little payoff: the origin's shell script → a one-click
  button, and the "make it fit 1800×100" constraint forced a genuinely better, calmer UI
  (a slim bar beats a big card).

## 8. Future Improvements (TODOs to investigate next time)

- **Don't duplicate the naming logic.** The app's `_next_glm_pi_name` re-implements the
  script's `glm-pi-<n>` scheme. Better: have the script print the name it *will* use to
  stdout and let the app read that, or expose a `--print-next-name` mode — one source of
  truth. TODO.
- **`mngr list --format json` is slow (~1-2s) per call.** The app shells out on every
  poll. A lighter status source (reading agent state files directly, or a longer poll
  interval) would cut load. TODO.
- **Global vs project skills.** Worth confirming with the pi maintainers whether there's a
  supported way to auto-enable user-level (`~/.agents/skills`) skills — that would make the
  "skills everywhere" fix a one-line settings change instead of worktree seeding. TODO.

## 9. Scripts written this session

- **`spawn_glm_pi_agent.sh`** (copied here; lives at `system/scripts/spawn_glm_pi_agent.sh`).
  Adapted from the origin's version (session 222). Spawns a new `pi-coding` agent on
  `z-ai/glm-5.2`. Two adaptations for this mind:
  - **Auth:** prefers a raw key from `data/.secrets/openrouter.env` if present; otherwise
    passes a harmless placeholder and lets the local latchkey relay
    (`openrouter-latchkey-proxy`) supply the real credential.
  - **Skills:** creates the agent `--from` the workspace with `--yes --no-ensure-clean`, so
    the worktree carries `.agents/skills` and the project is trusted — which is what makes
    pi load this mind's Minds skills.
  Usage: `bash system/scripts/spawn_glm_pi_agent.sh [name]` (auto-names `glm-pi-<n>` if no
  name). Requires the latchkey gateway reachable only when the agent later makes model
  calls, not at creation.

  (The `glm-spawner` app is not a standalone script, so it isn't copied here; it lives at
  `system/apps/glm_spawner/` — see section 10.)

## 10. Long-running servers / processes

All are supervisord programs in this mind (`system/supervisord.conf`); manage with
`supervisorctl`. Restart one with `supervisorctl restart <name>`; check with
`supervisorctl status <name>`; logs under `/var/log/supervisor/<name>-*.log`.

- **`glm-spawner`** (NEW this session) — the one-button spawner app. Flask on
  `127.0.0.1:8080`, tab at `/service/glm-spawner/`. Code: `system/apps/glm_spawner/`.
  Restart: `supervisorctl restart glm-spawner`. Frontend edits (its `assets/index.html`)
  are served fresh — no restart needed, just `python3 system/scripts/layout.py refresh
  glm-spawner`.
- **`openrouter-latchkey-proxy`** (from session 215) — the relay that fronts OpenRouter
  through the latchkey gateway so pi agents need no raw key. Stdlib server on
  `127.0.0.1:8085`. Code: `system/services/openrouter_latchkey_proxy/proxy.py`. Reads
  gateway creds from `data/.secrets/latchkey_gateway.env` (gitignored); if the OpenRouter
  grant is revoked, refresh that file and `supervisorctl restart openrouter-latchkey-proxy`.
- **pi-coding agents** (`glm-pi`, `glm-pi-2`, `glm-pi-3`) — mngr agents, each in its own
  tmux session and worktree; they show in `foreman` and `pi-console`. Manage with
  `uv run mngr list` / `mngr message <name> -m ...` / `mngr destroy <name> --force`. Spawn
  more via the glm-spawner button or `bash system/scripts/spawn_glm_pi_agent.sh`. They
  reply only while the latchkey gateway (operator's machine) is online.
