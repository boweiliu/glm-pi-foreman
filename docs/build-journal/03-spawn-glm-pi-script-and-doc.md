---
source_repo: boweiliu/bowei-thoughts
source_path: working-sessions/222-spawn-glm-pi-agents-script-and-session-doc/session-222.md
pulled: verbatim
modifications: none
---

# Working Session 222 — spawn-glm-pi script & session-doc follow-up

## 1. Original Ask & Evolution

This session continued directly from session 213. It began with the operator
asking to **bring up a third glm-pi agent** ("glm-pi3, just like number 2"),
then a **fourth** ("spawn another, 4th one"), using the same recipe established
in 213. The asks were simple and constant: replicate the working glm-pi-2
incantation for the new names.

The final, larger ask was: **"can you write down a doc on how to spawn glm pi
agents? if it's programmatic can you put it into a script?"** — i.e. crystallize
the manual recipe from 213 into (a) a reusable shell script and (b) a short
human-facing doc, so the incantation doesn't have to be re-derived each time.

The closing task: clone `boweiliu/bowei-thoughts`, create a new
`working-sessions/NNN-*` dir, copy the spawn doc in, write this session
summary, and commit + push — same finish ritual as 213.

## 2. Questions Asked & Answered

| Who raised | Question | Answer / discovery method |
|---|---|---|
| Operator | "try again now" (re-clone, from 213) | The primary latchkey gateway (127.0.0.1:1989) had recovered; a full clone went through cleanly (696 commits, `main`). Replaced the earlier shallow clone. |
| Operator | "spawn another, 4th one" | Re-ran the same `uv run mngr create ... pi-coding -- --provider openrouter --model z-ai/glm-5.2` with name `glm-pi4`. Came up WAITING. |
| Operator | "can you write down a doc on how to spawn glm pi agents? if it's programmatic can you put it into a script?" | Yes to both. Wrote `system/scripts/spawn_glm_pi_agent.sh` (executable, auto-loads the OpenRouter key, auto-names if no arg) and `docs/spawn-glm-pi-agents.md`. Tested both explicit-name and auto-name paths. |
| (self) | Where do scripts/docs live in this repo? | Read `system/scripts/README.md` and an existing script header (`minds_start_services_agent.sh`) to match conventions; scripts live in `system/scripts/`, docs in `docs/`. |

## 3. Thought Process & What I Did

1. **Confirm the gateway recovered.** Earlier in the session the primary
   latchkey gateway dropped large transfers and went offline. On "try again
   now", a `curl` to port 1989 returned 401 (alive). Ran a full
   `--single-branch --branch main` clone with the postBuffer/lowSpeed guards
   from 213 → succeeded (696 commits, full history). Swapped it in as the
   working clone at `.external_worktrees/bowei-thoughts/`.

2. **Spawn glm-pi3.** Re-used the exact recipe from 213: export
   `OPENROUTER_API_KEY` from `data/.secrets/openrouter.env`, run
   `uv run mngr create glm-pi3 pi-coding --pass-env OPENROUTER_API_KEY
   --no-connect -- --provider openrouter --model z-ai/glm-5.2`. Came up
   WAITING in `mngr list`.

3. **Spawn glm-pi4.** Same command with name `glm-pi4`. Came up WAITING.

4. **Decide script vs doc.** The recipe is fully programmatic (one shell
   command with a fixed model/provider and a known secrets file), so a script
   is the right artifact; the doc is the human-facing short version. I read
   `system/scripts/README.md` to match repo conventions (scripts live there,
   cohesive machinery lives in packages — this is a thin utility, so a script
   is appropriate).

5. **Write the script** (`system/scripts/spawn_glm_pi_agent.sh`):
   - resolves workspace root from the script's own location (works from any cwd);
   - loads `OPENROUTER_API_KEY` from `data/.secrets/openrouter.env` if unset;
   - auto-names the agent (next free `glm-pi-<n>`) when no arg is given, by
     scanning `mngr list` for existing `glm-pi<N>` names (handles both the
     `glm-pi-2` and `glm-pi3` styles);
   - uses `uv run mngr` (not bare `mngr` — the bare binary lacks the
     `pi_coding` plugin, the key footgun from 213);
   - passes `--no-connect` and the provider/model through to `pi`.

6. **Test the script.** Ran it with an explicit name (`glm-pi5`) → created.
   Ran it with no arg → auto-picked `glm-pi-6` → created. Both came up
   WAITING. Then destroyed the two test agents (`uv run mngr destroy --force`)
   to avoid littering the workspace, confirming `--force` is needed because
   the agents are running.

7. **Write the doc** (`docs/spawn-glm-pi-agents.md`): TL;DR, what each part of
   the command does (especially the `uv run mngr` vs bare `mngr` distinction),
   prerequisites, verifying/destroying, troubleshooting, and the
   custom-agent-type alternative (`[agent_types.glm_pi]` in mngr config).

8. **Finish ritual.** Pulled latest on `boweiliu/bowei-thoughts` (the repo
   had advanced to session 221 since 213), created
   `working-sessions/222-spawn-glm-pi-agents-script-and-session-doc/`,
   copied the spawn doc in, wrote this summary, committing + pushing next.

## 4. Results Observed

### Agents spawned this session

| Name | State | Model | Notes |
|---|---|---|---|
| glm-pi3 | WAITING | z-ai/glm-5.2 / openrouter | created via the manual recipe |
| glm-pi4 | WAITING | z-ai/glm-5.2 / openrouter | created via the manual recipe |
| glm-pi5 | (destroyed) | z-ai/glm-5.2 / openrouter | test of the script (explicit name); destroyed |
| glm-pi-6 | (destroyed) | z-ai/glm-5.2 / openrouter | test of the script (auto-name); destroyed |

Current glm-pi fleet after cleanup: glm-pi, glm-pi-2, glm-pi3, glm-pi4.

### Artifacts produced

| File | Purpose |
|---|---|
| `system/scripts/spawn_glm_pi_agent.sh` | Executable shell script: spawn a glm-pi agent by name or auto-name. Loads OpenRouter key, uses `uv run mngr`, passes provider/model to `pi`. |
| `docs/spawn-glm-pi-agents.md` | Human-facing doc: TL;DR, command breakdown, prerequisites, verify/destroy, troubleshooting, custom-type alternative. |
| `working-sessions/222-.../spawn-glm-pi-agents.md` | Copy of the doc committed to bowei-thoughts. |
| `working-sessions/222-.../session-222.md` | This session summary. |

- Script syntax validated (`bash -n`); both invocation paths tested end-to-end
  against real `mngr create`.
- Full clone of boweiliu/bowei-thoughts re-established (696 commits) replacing
  the shallow clone from 213.

## 5. Hiccups

- **None material this session.** The primary latchkey gateway, which dropped
  large transfers in 213, recovered and handled the full clone cleanly on the
  first "try again now". The recipe from 213 (`uv run mngr`, secrets from
  `data/.secrets`, `--pass-env`) reproduced without surprises for glm-pi3 and
  glm-pi4.
- **Minor: `mngr destroy` needs `--force` for running agents**, and the
  default prompt is interactive (`[y/N]`). Feeding `echo "y" |` + `--force`
  worked for the test-agent cleanup. Worth knowing for scripted teardown.

## 6. What's Next

- **Commit the script + doc to the workspace repo.** They currently exist only
  as uncommitted working files in the live workspace (`system/scripts/` and
  `docs/`). Not yet committed — offer to commit when the operator confirms.
- **Optional: wire a foreman front-page shortcut** (`mngr foreman set-shortcut
  new-glm-pi 'system/scripts/spawn_glm_pi_agent.sh'`) so the spawn is one click
  from the foreman home page. Offered in 213, still open.
- **Optional: add a `glm_pi` custom agent type** to mngr config so even the
  script's `-- --provider ... --model ...` tail is unnecessary. Offered in
  213, still open.
- **Carry-over from 213:** the github-repos table sort still doesn't reorder
  rows on header click (pre-existing); the github-repos app is still
  git-untracked on the live workspace `main` branch.

## 7. Reflections & Gut Feelings

This was a short, clean crystallization session. The real value of 213 wasn't
the two agents it spawned — it was discovering the recipe (`uv run mngr`, the
secrets path, the model id). 222 just turned that recipe into a script so the
next "spawn another" is one command instead of re-reading the README and
re-deriving the `uv run mngr` footgun.

I liked making the script self-locating (resolves the workspace root from its
own path) so it works from any cwd, and auto-naming so the operator doesn't
even have to pick a number. Testing both paths and then cleaning up the test
agents felt like the right discipline — a script that leaves litter behind is
a script that teaches bad habits.

The doc deliberately leads with the TL;DR and the one big footgun (bare `mngr`
vs `uv run mngr`), because that's the thing that actually cost time in 213.
Everything else is reference.

## 8. Future Improvements

- **TODO: investigate a `glm_pi` custom agent type** in mngr config
  (`[agent_types.glm_pi] parent_type = "pi-coding", cli_args = "--provider
  openrouter --model z-ai/glm-5.2"`), so the spawn script could be even
  simpler (`uv run mngr create <name> glm_pi`) and the provider/model wouldn't
  be duplicated between the script and any future config. Lower friction and a
  single source of truth for the model id.
- **TODO: consider making the script destroy-test-agents easier** — the
  `mngr destroy` interactive prompt + `--force` requirement is awkward for
  scripted teardown. A `--yes` flag on `mngr destroy` (if it doesn't exist)
  would let the script offer a clean `spawn-and-test` mode; worth checking
  whether `mngr destroy` already has a non-interactive flag beyond piping `y`.
- **TODO: the auto-name scan re-runs `uv run mngr list` in a loop** (once per
  candidate number) to find the next free name. For a large fleet this is
  O(n) subprocess spawns. A single `mngr list | awk` to find the max existing
  number would be cheaper and cleaner — flagged for a future polish.
- **TODO: pin the pi-coding plugin / pi CLI version** in the script or doc
  so a future `pi` major-version bump doesn't silently change behavior.
  The plugin has a `version` tunable for exactly this; currently unset
  (installs latest). Worth deciding whether to pin for reproducibility.
