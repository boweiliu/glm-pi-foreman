# Build journal

This directory is the working history behind the **GLM-5.2 pi agent with
Foreman web UI** inspiration. It collects the author's session write-ups from
the work that built, published, and adopted this snapshot, kept verbatim so the
hard-won gotchas survive alongside the code.

These are case studies, not part of the inspiration's boot contract. The
inspiration's manifest is [`inspiration-glm-pi-foreman.md`](../../inspiration-glm-pi-foreman.md);
nothing here is loaded at adopt time. Read these to understand *why* the
included paths look the way they do, and to skip the traps the author already
hit.

Each entry follows the same structure: original ask and how it evolved, the
questions asked and answered, the thought process, what was observed, the
hiccups, what's next, reflections, and future improvements.

## Entries

1. **[01 — Foreman pi agent through a real mngr web UI](01-foreman-pi-agent-through-mngr-ui.md)**
   The originating session. Started as "is there a pi branch to merge?" and
   became: install the pi-coding plugin, provision Node 22 (the box ships Node
   20 and pi crashes on it), build a polling `pi-console`, then adopt Minh's
   Foreman PR #2543 and fix its two tab-proxy prefix bugs (`appPath()` /
   `withBase()`). The recurring root cause: Foreman assumes it is served at
   `/`. Provider bounced OpenRouter -> HuggingFace-via-latchkey -> back to
   OpenRouter when HF credits ran out.

2. **[02 — Publishing the inspiration + the shallow-clone push fix](02-publish-inspiration-and-shallow-clone-fix.md)**
   Making the Node-22 provisioning durable (it lived outside git), committing
   the previously-uncommitted foreman/pi-console/github-repos work, and
   assembling + publishing the bootable snapshot. Hit a silent shallow-clone
   bug: the push failed with `did not receive expected object d60d913e`
   because the workspace is shallow by design and the shallow boundary fell at
   a template merge commit. Fix: fetch the full template ancestry into a fresh
   repo and push from there. Submitted upstream as PR #399 to
   `default-workspace-template`.

3. **[03 — Spawn-glm-pi script and doc](03-spawn-glm-pi-script-and-doc.md)**
   Crystallized the manual `uv run mngr create ... pi-coding` recipe into a
   reusable script and a short human-facing doc. The one big footgun: the bare
   `mngr` on PATH lacks the `pi_coding` plugin; you must use `uv run mngr`.
   Companion how-to: [03b — Spawning glm-pi agents](03b-spawn-glm-pi-agents-howto.md).

4. **[04 — Adoption: GLM-5.2 auth via a Latchkey OpenRouter grant](04-adoption-latchkey-openrouter-auth.md)**
   Adopting this inspiration into a fresh mind without pasting a raw
   OpenRouter key. The grant is agent-scoped, but the override JWT has no
   expiry (just a pointer to an approved-permissions file), so a small local
   relay that strips the client `Authorization` and adds the two gateway
   headers lets a background pi agent "pretend to be" the approving agent. Also
   found and fixed the latent pi-CLI-install bug (see entry 05) and opened PR #1
   (`smoother-adoption`) back to this repo.

5. **[05 — "pi agents have no skills/docs" diagnosis](05-missing-skills-diagnosis.md)**
   The skills and docs were fine; the agent just never started. The published
   `1150-node22-pi.sh` env.d unit writes a `pi` *wrapper* but never
   `npm install`s pi, so on a fresh adoption pi crashes at launch with
   `Cannot find module .../dist/cli.js`. Invisible at publish time because the
   publisher's machine already had pi installed. The fix already existed on
   the unmerged `smoother-adoption` branch; the real work was connecting the
   symptom to that fix.

6. **[06 — Skills fix and the one-button spawner app](06-skills-fix-and-spawner-app.md)**
   Why pi agents load (or don't load) the workspace skills: pi scans
   `.agents/skills` from cwd up to the git root, only for a *trusted* project,
   and user-level/global skills are disabled by default. So an agent sourced
   from a `/tmp` scratch repo gets 0 skills; one `--from` the workspace gets
   all 35. Plus a minimal one-button Flask spawner app.

## Symptom -> fix map

[`SYMPTOM-FIX-MAP.md`](SYMPTOM-FIX-MAP.md) is the paper trail that every
symptom/hole in these entries has a concrete artifact fix in the shipped tree
(or is explicitly marked as a deliberate non-fix). It records the exact
`file:line` of each shipped fix. Read it if you want to verify that a lesson
here is actually backed by code, not just narrative.

## Source and fidelity

Each entry begins with a YAML metadata block recording where it came from and
how it was transcribed:

```yaml
---
source_repo: boweiliu/bowei-thoughts
source_path: working-sessions/<NNN>-<slug>/<file>.md
pulled: verbatim        # verbatim | modified
modifications: none     # none, or a short note on what changed and roughly how much
---
```

All current entries are `pulled: verbatim` / `modifications: none` — copied
character-for-character from the author's private `boweiliu/bowei-thoughts`
repo. If a future entry is lightly edited (e.g. to redact a secret or trim a
tangent), set `pulled: modified` and say what changed in `modifications`.

## Themes across the entries

- **pi requires Node >= 22.19; the template ships Node 20.** The env.d unit
  provisions it, and (after the entry-05 fix) installs the pi CLI itself under
  Node 22's npm. If you hit `undici: webidl... is not a function` or
  `Cannot find module .../dist/cli.js`, look here first.
- **Use `uv run mngr`, not the bare `mngr`.** Only the workspace venv has the
  pi-coding plugin loaded.
- **Foreman assumes it is served at `/`.** Behind the workspace tab proxy at
  `/service/foreman/` every symptom (empty agent name, SSE stall, click bouncing
  out of the app) traces back to that one assumption.
- **Skills load from the agent's own worktree, gated on project trust.** Source
  agents `--from` the workspace if you want the Minds skills.
- **A live hot-mod is a debt that compounds when you walk away.** Prove things
  live, then remove the patch; the durable path is the upstream PRs.
