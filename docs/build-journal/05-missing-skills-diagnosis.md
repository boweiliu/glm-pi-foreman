---
source_repo: boweiliu/bowei-thoughts
source_path: working-sessions/223-glm-pi-foreman-inspiration-missing-skills-diagnosis/session-223.md
pulled: verbatim
modifications: none
---

# Working Session 223 — glm-pi-foreman inspiration: "pi agents have no skills/docs" diagnosis

## 1. Original Ask & Evolution

The operator opened with three linked questions about the state of this
machine: which repos it pushes up to, whether there are any public
inspirations and/or private committed copies. That was a warm-up read on
current state.

The real ask came next: **"there's a problem with the inspo, i've been trying
to fix. it seems like when the inpso is cloned down, the pi agents dont have
the right agent skills or docs. do you have any idea why"** — i.e. diagnose
why a mind created from the published `glm-pi-foreman` inspiration boots pi
agents that appear to be missing the workspace's skills and docs.

The session closed with the standard finish ritual: clone `boweiliu/bowei-thoughts`,
create a new `working-sessions/NNN-*` dir, write this session summary, commit
and push. The operator also confirmed mid-session that pulling in a
particular branch fixed the adoption, closing the loop.

## 2. Questions Asked & Answered

| Who raised | Question | Answer / discovery method |
|---|---|---|
| Operator | What's the current state? Which repos are pushed up? Any public inspirations / private committed copies? | `git remote -v`, `git worktree list`, `git ls-remote` through the latchkey gateway, and reading `docs/VERSION_HISTORY.md` + `README.md`. One published inspiration (`glm-pi-foreman`, v1), one private sync repo (`boweiliu/minds-workspace-sync`). |
| Operator | Why do pi agents cloned down from the inspiration lack the right skills/docs? | Cloned the published inspiration repo into a tmpdir and diffed it against the live workspace. The `.agents/skills/`, `CLAUDE.md`, and `docs/` sets are byte-identical — so the skills/docs ARE shipped. The actual defect is that the published `system/scripts/env.d/1150-node22-pi.sh` writes a `pi` wrapper but never `npm install`s pi, so pi crashes at launch (`Cannot find module .../dist/cli.js`) and the agent process never starts — which reads as "empty agent, no skills/docs." |
| (self) | Did the publisher already know/fix this? | Checked the inspiration repo's other branches: `smoother-adoption` (PR #1, unmerged) already fixes it in commit `fix: install the pi CLI in the node22 env.d unit` and documents the bug in a new `SUGGESTIONS.md`. The fix was never merged to `main` and never republished as v2. |
| Operator | (implicit) Did the fix work? | Operator reported "it worked so we're done here" after pulling in the branch — confirming the `smoother-adoption` fix resolves the adoption. |

## 3. Thought Process & What I Did

1. **State survey (warm-up).** Ran `git remote -v`, `git branch -a`,
   `git worktree list`, and `git status` across all five worktrees. Found
   three remotes (`origin` = private sync, `upstream`/`official` = template),
   GitHub sync ON with the `github-sync` watchdog RUNNING, one published
   inspiration recorded in `docs/VERSION_HISTORY.md`, and the `mngr/glm-pi*`
   branches local-only (not pushed to `origin`).

2. **Clone the published inspiration to inspect it.** Cloned
   `boweiliu/glm-pi-foreman` (via the latchkey gateway at 127.0.0.1:1989)
   into a fresh `/tmp/glm-pi-foreman-inspect`. Confirmed it carries the full
   template base plus the four feature paths named in the manifest's
   `include:` block.

3. **Diff skills/docs/CLAUDE.md between published and live.**
   `diff <(ls .agents/skills/)` and a `CLAUDE.md` content diff both came
   back identical (only `docs/VERSION_HISTORY.md` differs, which is
   expected — it's append-only publisher-side state). Conclusion: the
   skills and docs ARE in the published snapshot.

4. **Suspected pi's discovery rules instead.** Read pi's bundled
   `README.md` and `docs/skills.md` (`/usr/local/lib/node_modules/
   @earendil-works/pi-coding-agent/...`). Pi loads project skills from
   `.agents/skills/` in the cwd up to the git root and loads `CLAUDE.md`
   from the cwd. Since the pi-coding agent runs in a git worktree of the
   repo, it should see all of these at its root. So discovery looked fine
   on paper.

5. **Inspected a live pi agent's config.** Read
   `/home/user/.mngr/agents/agent-d1f5ae420a7d4eada8a8538b1be58a62/data.json`
   (the `glm-pi4` agent): `type = pi-coding`, work_dir = the glm-pi4
   worktree, command invokes `pi --provider openrouter --model z-ai/glm-5.2
   -e .../mngr_pi_lifecycle.ts`. The command shape was correct.

6. **Inspected the pi install on this machine.** `ls /usr/local/bin/pi`
   showed the wrapper present; `ls .../pi-coding-agent/dist/cli.js` showed
   the CLI present (mtime 09:59, before the wrapper at 15:17). So on the
   *publisher's* machine pi works because pi was already npm-installed by
   something earlier — making the bug invisible at publish time.

7. **Read the published env.d unit.** The `main`-branch
   `1150-node22-pi.sh` provisions Node 22 and writes the wrapper, and its
   comment says "the mngr_pi_coding plugin npm-installs
   `@earendil-works/pi-coding-agent` globally when a pi agent is created."
   No `npm install` in the script itself.

8. **Read the plugin to check that assumption.** The
   `mngr_pi_coding` plugin's `get_install_command` only runs when
   `check_installation` is on and no `pi` binary is on PATH — but the
   env.d unit has already put the wrapper on PATH, so the plugin skips.
   And even if it ran, the on-PATH npm is Node 20 while pi's `engines`
   require Node >= 22.19. So pi is never installed on a fresh adoption.

9. **Checked for an existing fix.** `git fetch origin smoother-adoption`
   in the inspiration clone. The branch has four commits; the
   `fix: install the pi CLI in the node22 env.d unit` one makes the env.d
   unit `npm install` pi with Node 22's own npm before writing the
   wrapper. `SUGGESTIONS.md` on the same branch documents the bug and the
   three back-changes. But `main` is still at `ecc946c6` (v1) and
   `VERSION_HISTORY.md` lists only v1, so adopters still pull the broken
   snapshot.

10. **Reported and asked for symptom confirmation.** Surfaced the
    diagnosis and explicitly flagged the ambiguity in "no skills or docs":
    if the agents actually *start* but then ignore `tk`/style guide etc.,
    that's a different (pi context-discovery / trust) bug, not the CLI
    crash. Asked the operator which symptom they were seeing.

11. **Operator pulled in the branch and confirmed it worked.** Then ran
    the finish ritual (this doc).

## 4. Results Observed

- **Published inspiration state:**
  - Repo: `github.com/boweiliu/glm-pi-foreman`, `main` at `ecc946c6`,
    version `v1` (per `inspiration-glm-pi-foreman.md` front-matter and
    `docs/VERSION_HISTORY.md`).
  - Branches on the repo: `main`, `smoother-adoption` (+ PR #1).
  - `smoother-adoption` is **unmerged**; `main` still ships the bug.

- **Published snapshot contents (clone at
  `/tmp/glm-pi-foreman-inspect`):**

  | Path | Present? | Notes |
  |---|---|---|
  | `.agents/skills/` (35 skills) | yes | byte-identical to live workspace |
  | `CLAUDE.md` | yes | byte-identical to live workspace |
  | `docs/` | yes | minus `VERSION_HISTORY.md` (publisher-side, expected) |
  | `system/vendor/mngr/libs/mngr_pi_coding` | yes | full plugin vendored |
  | `system/vendor/mngr/libs/mngr_foreman` | yes | full plugin vendored |
  | `system/apps/pi_console` | yes | |
  | `system/scripts/env.d/1150-node22-pi.sh` | yes | **defective — no `npm install` of pi** |
  | `pyproject.toml` | yes | registers pi-coding + foreman plugins |
  | `system/supervisord.conf` | yes | pi-console (8082) + foreman (8083) |

- **The bug, precisely:** `1150-node22-pi.sh` writes `/usr/local/bin/pi`
  as a wrapper that `exec`s
  `/usr/local/lib/node_modules/@earendil-works/pi-coding-agent/dist/cli.js`
  under Node 22, but never installs that file. On a fresh adoption pi
  crashes at launch with `Cannot find module .../dist/cli.js`. The agent
  process never starts, so it loads no skills and no docs — which reads
  exactly like "the pi agents don't have the right skills or docs."

- **Why the publisher never hit it:** pi's `cli.js` was already present on
  the publisher's machine (mtime 09:59, before the wrapper at 15:17), so
  the publisher's own agents worked and the bug was invisible at publish
  time.

- **The fix (on `smoother-adoption`, confirmed working by operator):** the
  env.d unit `npm install -g --prefix /usr/local @earendil-works/pi-coding-agent`
  using Node 22's own npm, removing any stale wrapper first so npm doesn't
  refuse to overwrite it, then rewriting the wrapper.

- **Machine state recap (from the warm-up):**

  | Remote | Repo | Role |
  |---|---|---|
  | `origin` | `boweiliu/minds-workspace-sync` (private) | auto-push on every commit; `main` up to date |
  | `upstream` / `official` | `imbue-ai/default-workspace-template` | read-only template source |

  - GitHub sync ON; `github-sync` watchdog RUNNING.
  - 5 worktrees (`main`, `mngr/glm-pi`, `mngr/glm-pi-2`, `mngr/glm-pi-3`,
    `mngr/glm-pi-4`); the four `mngr/glm-pi*` branches are local-only
    (not pushed to `origin`).
  - One published inspiration: `glm-pi-foreman` v1. No adopted
    inspirations.

## 5. Hiccups

- **The bug was invisible at publish time because the publisher's machine
  already had pi installed.** The env.d unit's "the plugin npm-installs
  pi" assumption is only wrong on a *fresh* machine; on the machine that
  published v1, pi's `cli.js` predated the wrapper, so everything worked.
  This is the classic "works on my machine" trap: the publish-time
  environment silently masked the defect.

- **The fix existed but was never shipped.** The `smoother-adoption`
  branch + PR #1 already contained the fix and a `SUGGESTIONS.md`
  write-up from an earlier adoption test, but it wasn't merged to `main`
  and v1 was never superseded by a v2. So the diagnosis was as much
  "merge and republish" as it was "find the bug."

- **Ambiguous symptom language.** "Pi agents don't have the right skills
  or docs" can mean two different things: (a) the agent process crashes
  before loading anything (the actual bug), or (b) the agent starts but
  ignores workspace context files (a different, pi discovery/trust bug).
  I flagged this ambiguity to the operator and asked which symptom they
  were seeing before assuming the diagnosis was complete.

## 6. What's Next

- **Republish the inspiration as v2.** Merge `smoother-adoption` into
  `main` (or cherry-pick at least the `fix: install the pi CLI` commit)
  and run `update-published-inspiration` to cut v2. Update the
  manifest's "How it works / Prerequisites" to note that the env.d unit
  now installs pi itself (drop the "the plugin npm-installs pi"
  assumption), per `SUGGESTIONS.md`.

- **Decide on the other two `smoother-adoption` changes.** The branch
  also carries `fix: pi-console reports the real provider (openrouter,
  not huggingface)` (cosmetic) and an opt-in `feat: latchkey OpenRouter
  auth` (an alternative to pasting a raw key). Worth a deliberate
  keep/drop decision rather than merging wholesale.

- **Push the `mngr/glm-pi*` branches to `origin`** (or merge them to
  `main`) so that in-flight work is backed up to GitHub. Currently only
  `main` auto-syncs; the four worktree branches are local-only.

- **Add a publish-time guard.** Consider an inspiration-publish check
  that verifies a referenced env.d unit's target binary actually gets
  installed by *something* in the snapshot, so a "wrapper with no
  installer" gap can't ship again. (See Future improvements.)

## 7. Reflections & Gut Feelings

The diagnosis was satisfying because the symptom ("no skills/docs")
pointed away from the cause. The skills and docs were fine; the agent
just never started. Once I diffed the published tree and saw the
skills/CLAUDE.md were byte-identical to live, the only remaining
explanation was "pi doesn't run," which led straight to the env.d unit
and the missing `npm install`.

The deeper lesson is environmental masking. The publisher's machine had
pi pre-installed, so v1 passed its only "test" (the publisher's own
agents) and the broken env.d unit shipped. The fix already lived on an
unmerged branch from a prior adoption test — the real work this session
was connecting the operator's symptom to that existing fix, not writing
new code.

The `smoother-adoption` branch is a nice artifact: it's an adoption-test
ledger that captured exactly the back-changes a fresh adopter would
need. The workflow gap is that nothing *forced* those back-changes back
into `main` and a v2 republish. That's the one process change I'd want
to land.

## 8. Future Improvements

- **TODO: publish-time "is it bootable" check for env.d units.** The
  publish-inspiration skill already has a strong "AN INSPIRATION MUST BE
  BOOTABLE" guardrail, but it's prose, not enforced. A cheap automated
  check: for each env.d unit in the snapshot, parse the wrapper/target
  binaries it writes and verify *some* unit (or the plugin it depends
  on) actually installs the referenced file. Would have caught the
  "wrapper with no installer" gap before v1 shipped. Worth investigating
  as a `publish-inspiration` hardening step.

- **TODO: force-merge / republish gate on adoption-test branches.** When
  an adoption test produces back-change suggestions (the
  `SUGGESTIONS.md` pattern), nothing currently tracks whether they were
  merged and republished. A small ledger or a `update-published-inspiration`
  pre-flight that surfaces unmerged `suggest-upstream/*` or
  `smoother-adoption`-style branches would keep the "fix exists but
  unshipped" gap from recurring.

- **TODO: consider reusing a node version manager instead of a pinned
  /opt/node22 install.** The env.d unit hand-rolls a Node 22 install
  alongside system Node 20. If a project already standardized on `mise`
  or `nvm` for node version selection, the unit could pin a Node 22
  channel through that instead of a bespoke tarball + checksum pair
  (which is also arch-limited — the manifest's "Holes" flags that only
  linux x64/arm64 checksums are present). Lower priority; the current
  unit works, but it's one more thing to keep in sync with Node releases.
