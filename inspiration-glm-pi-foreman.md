---
title: GLM-5.2 pi agent with Foreman web UI
description: A working GLM-5.2 coding agent running through OpenRouter (no Claude credits) with a web UI to drive it -- Foreman for the live agent dashboard/chat/terminal, pi-console for a lightweight polling chat, with Node 22 auto-provisioned on boot.
thumbnail: inspiration-glm-pi-foreman.svg
version: v2
format: v1
---

# GLM-5.2 pi agent with Foreman web UI

This file is the manifest for the **GLM-5.2 pi agent with Foreman web UI** inspiration (slug:
`glm-pi-foreman`). It is the one document a future agent reads to understand,
present, and adapt this inspiration. If you are an agent in a mind that was
created from this inspiration, this file is your script: read all of it, then
follow "How to adapt it" below.

## What it is

A working GLM-5.2 coding agent running through OpenRouter (no Claude credits) with a web UI to drive it -- Foreman for the live agent dashboard/chat/terminal, pi-console for a lightweight polling chat, with Node 22 auto-provisioned on boot.

Running a coding agent normally burns Claude credits. This inspiration turns a
fresh mind into a workspace where the coding agent runs on GLM-5.2 through
OpenRouter instead, and gives you a web UI to drive it -- no terminal required.
When a mind is created from this snapshot, first boot provisions the Node 22
runtime the agent needs, registers the GLM-5.2-on-OpenRouter agent type so
`uv run mngr create <name> pi-coding -- --provider openrouter --model
z-ai/glm-5.2` works out of the box, and stands up two browser tabs. The
**Foreman** tab is a live control panel: a list of every running mngr agent,
each one's chat transcript with a box to send it messages, and a real in-browser
terminal (xterm.js) that attaches to any agent -- so a GLM-5.2 pi agent shows
its actual TUI right in the tab. The **pi-console** tab is a lighter-weight chat
console for the same agents that polls for new messages instead of streaming, so
it stays responsive behind the workspace's tab proxy. The user supplies their
own OpenRouter API key; nothing else is needed to start coding with GLM-5.2.

## How it works

The snapshot includes these paths (each is a repo-root-relative path copied
from the original mind onto a clean default-workspace-template base):

- `system/vendor/mngr/libs/mngr_foreman`
- `system/apps/pi_console`
- `system/scripts/env.d/1150-node22-pi.sh`
- `pyproject.toml`
- `system/supervisord.conf`

What each path is and the role it plays:

- **`system/vendor/mngr/libs/mngr_foreman`** -- Minh's vendored foreman plugin
  (from mngr PR #2543). It registers the `mngr foreman` command, a web
  remote-control for mngr agents: a live agent list, per-agent transcript view
  with a send box, and an xterm.js web terminal that attaches to any agent type
  (so a pi-coding agent's real TUI renders in the browser). This is the core
  feature of the inspiration. Its `static/app.js` carries two prefix-awareness
  fixes (`appPath()` / `withBase()`) so all of its API calls and asset URLs
  resolve correctly when served behind the workspace tab proxy at
  `/service/foreman/` rather than at the server root.
- **`system/apps/pi_console`** -- a lightweight Flask chat console (its own
  Python app package) that drives pi-coding agents by shelling out to the
  workspace `mngr` (which has the pi-coding plugin) for its `/api/agents`,
  `/api/transcript`, and `/api/send` endpoints. It *polls* the transcript rather
  than using SSE, which is what lets it work reliably behind the tab proxy that
  buffers streamed responses.
- **`system/scripts/env.d/1150-node22-pi.sh`** -- an idempotent env.d unit run at
  every boot by the `env-converge` service. pi requires Node >= 22.19 but the
  template image ships Node 20, so this installs a pinned Node 22 (v22.23.2, with
  sha256 checksums for linux x64 and arm64) at `/opt/node22`, **installs the pi
  CLI itself** with Node 22's own npm to the `/usr/local` prefix, and writes a
  `/usr/local/bin/pi` wrapper that execs the pi CLI under that Node. (v1 only
  wrote the wrapper and assumed the `mngr_pi_coding` plugin would `npm install`
  pi -- but the plugin skips when the wrapper is already on PATH, and the system
  npm is Node 20 which pi's `engines` rejects, so pi was never installed and a
  fresh adoption crashed at launch with `Cannot find module .../dist/cli.js`.
  The unit now installs pi directly.) It runs a fast satisfied-check and is a
  no-op once Node 22 and pi are in place.
- **`pyproject.toml`** -- the workspace project definition, overlaid on the base
  so it registers the pieces above: the `imbue-mngr-pi-coding` dev dependency +
  editable source (so `uv run mngr create ... pi-coding` discovers the agent type
  in the workspace venv), the `imbue-mngr-foreman` dev dependency + editable
  source (so `uv run mngr foreman` is available), and the `pi-console` app as a
  workspace dependency + source.
- **`system/supervisord.conf`** -- overlaid on the base to add two supervised
  service programs. `[program:pi-console]` registers port 8082 via
  `forward_port.py --name pi-console` and runs `uv run pi-console`;
  `[program:foreman]` registers port 8083 via `forward_port.py --name foreman`
  and runs `uv run mngr foreman --host 127.0.0.1 --port 8083`. Both are wrapped
  in `oom_tag_service.py user` so they sit in the user-service OOM band, and both
  are surfaced as workspace tabs (`/service/pi-console/` and `/service/foreman/`)
  by the port registration.

At runtime: env-converge runs the Node 22 unit on boot; supervisord starts the
two service programs; forward_port.py exposes each as a proxied tab; and the
pi-coding agent type (registered through pyproject) is what both UIs drive. The
pi agent itself reaches GLM-5.2 on OpenRouter directly, using the adopter's
OpenRouter key -- no connector or proxy in between.

## Recipe

This inspiration is version `v1` (front-matter `version:`).
It is not a fork of the workspace it came from -- it is DERIVED from it by the
recipe below: include these paths, leave these out, apply these
published-version rules. An update re-runs the recipe against the current
workspace and publishes the result as the next version, so anything excluded
here stays excluded even though it still exists in the source workspace. This
block is the durable home of that recipe -- a later update reads it back from
here.

```yaml
version: v2
include:
  - system/vendor/mngr/libs/mngr_foreman
  - system/apps/pi_console
  - system/scripts/env.d/1150-node22-pi.sh
  - system/scripts/env.d/1160-pi-openrouter-latchkey.sh
  - system/services/openrouter_latchkey_proxy
  - system/scripts/spawn_glm_pi_agent.sh
  - pyproject.toml
  - system/supervisord.conf
data_include: []
exclude:
  - system/apps/github_repos (the ag-grid repos table -- operator asked to exclude it; its wiring is stripped from pyproject/supervisord)
  - data/ (all workspace data, memories, tickets, secrets)
  - data/.secrets/openrouter.env (the operator's OpenRouter key -- personal secret, adopter provides their own)
  - data/.secrets/latchkey_gateway.env (the opt-in latchkey gateway creds; adopter provides their own if they enable the latchkey path)
modification_rules:
  - Remove the github-repos dependency and its workspace source mapping from pyproject.toml
  - Remove the [program:github-repos] supervisord block
```

## Prerequisites

Activation requirements: what the adopting agent must SET UP -- and must
INITIATE ITSELF during setup, before asking how to adapt -- for this
inspiration to run against the new user's own accounts/data. One line per
requirement, in this machine-readable form (greppable by `requires_`):

- requires_secret: OPENROUTER_API_KEY (an OpenRouter API key, sk-or-..., used by the pi-coding agent to reach z-ai/glm-5.2; pass via --env-file or --pass-env OPENROUTER_API_KEY at agent creation)

There are no latchkey permissions required by default: OpenRouter is reached
directly by pi with the adopter's key, not through any connector, so there are no
`requires_permission` lines. The web UIs (Foreman, pi-console) only drive local
mngr agents and need no external permissions of their own.

**Opt-in alternative -- latchkey OpenRouter auth.** Instead of pasting a raw
`OPENROUTER_API_KEY`, an adopter can route the pi agent through their **latchkey**
OpenRouter grant, so no raw key lives in the agent. This is fully gated and off
by default: it activates only when the adopter creates
`data/.secrets/latchkey_gateway.env` (the three gateway credential values). When
absent, the raw-key flow above is unchanged. The pieces ship but start disabled:
`system/services/openrouter_latchkey_proxy/` (a stdlib relay that strips pi's
`Authorization` and adds the gateway headers -- needed because pi always sends
`Authorization` and the gateway rejects a second one), a pi extension that
repoints the built-in `openrouter` provider at the relay, and
`system/scripts/env.d/1160-pi-openrouter-latchkey.sh` to install it. Caveat for
adopters who enable it: model calls then depend on the latchkey gateway being
reachable (the user's machine; a secondary/cloud gateway may be unconfigured).

The welcome skill (generated with this snapshot) drives the adopter through
this on first boot: it requests the OpenRouter key, runs the Node 22
provisioning, and creates the GLM-5.2 pi-coding agent.

## How to adapt it

Instructions for the NEXT agent -- the one adapting this inspiration into a
new mind. This is the `use-inspiration` skill's template path; in short:

1. Read this entire file first, especially "Prerequisites" and "Holes"
   below -- Prerequisites are your SETUP agenda, Holes are your ADAPTATION
   agenda.
2. Present the inspiration to the user in plain, non-technical language: what
   it is, what it does, and what it needs from them (name the Prerequisites).
3. Ask whether they want to use the same connectors (e.g. their own Slack).
   If YES: ACTIVATE FIRST -- initiate every `requires_permission` line NOW
   via a latchkey permission request (see the `latchkey` skill; the request
   opens the approval/login flow in the minds app), wire up any
   `requires_secret` values, start the services, and get the app showing
   THE USER'S OWN DATA. Done for a data-backed app means the user can open it
   and see their own data -- NOT that a service starts or an endpoint returns
   200. Then tell them it is live and to take a look.
4. Only AFTER that (or immediately, if they chose different connectors -- the
   swap is then the first adaptation) ask: "How do you want to adapt it?"
5. Work through each hole interactively, one at a time. Translate each into
   plain language, ask for a decision only when you genuinely need one, and
   resolve the obvious ones yourself.
6. When done, append a dated entry to "Adaptation history" below (never
   rewrite earlier entries) and commit.

## Holes

- **Model and provider are hardcoded to `z-ai/glm-5.2` on OpenRouter.** The
  agent is created with `--provider openrouter --model z-ai/glm-5.2`. An adopter
  who wants a different model (or a different provider entirely -- e.g.
  HuggingFace via a custom pi extension) must change the `mngr create` arguments;
  nothing auto-detects the choice.
- **No OpenRouter key ships.** The key is the adopter's own personal secret; the
  snapshot deliberately contains none. Until one is provided (see Prerequisites,
  or the opt-in latchkey path), the pi agent cannot reach GLM-5.2. This is a
  setup requirement, noted here only because it is why a freshly-adopted agent
  will not run until configured.
- **Foreman's chat-transcript view streams via SSE, which the workspace tab proxy
  buffers**, so the live chat view in the Foreman tab may stall (appear to hang)
  behind the tab. The web *terminal* works, and **pi-console is the polling
  fallback** that does not stall. Properly fixing the streaming is a change to the
  tab proxy in `system_interface`, which is outside this inspiration.
- **The Node 22 env.d unit pins v22.23.2 with sha256 checksums for linux x64 and
  arm64 only.** On any other platform/architecture the checksum verification will
  not match and provisioning will fail; adapting to a new arch means adding its
  checksum.
- **pi skills load from the agent's own worktree, gated on project trust.** pi
  scans `.agents/skills/` from the cwd up to the git root, and only for a
  *trusted* project; user-level (`~/.agents/skills`) and global skills are
  disabled by default. So an agent created `--from` a `/tmp` scratch repo starts
  with **0 skills**, while one created `--from` the workspace loads all of them.
  **This snapshot ships `system/scripts/spawn_glm_pi_agent.sh`, which creates
  the agent `--from` the workspace root** (`--yes --no-ensure-clean`) so the
  skills preload; use it (or mirror its `--from` flag) when spawning. Creating
  from a bare/scratch source loads none.
- **Use `uv run mngr`, not the bare `mngr`.** The `mngr` on PATH does not load
  the `pi_coding` plugin and rejects `pi-coding` as an unknown agent type; only
  `uv run mngr` from the workspace root loads it. This is the most common footgun
  when spawning agents by hand.
- **GLM-5.2 may claim to be "Claude, made by Anthropic"** when asked who it is.
  This is cosmetic -- the pi session JSONL records the authoritative
  `provider`/`model`, independent of the model's self-description. Do not be
  fooled by it.
- **pi-console overlaps with Foreman.** Foreman already does list + transcript +
  send + a web terminal, so pi-console (a lighter polling chat) is now largely
  redundant. It's kept here as the **polling fallback** for the Foreman SSE-stall
  hole above -- pi-console polls instead of streaming, so it stays responsive
  behind the tab proxy where Foreman's live view can hang. An adopter who doesn't
  hit the SSE stall, or who fixes the tab proxy, can drop pi-console entirely.
- **`mngr list --format json` shape differs by entrypoint** -- it returns
  `{"agents":[...]}` from one mngr entrypoint and a bare list from another. The
  pi-console and any hand-rolled scripting against mngr must handle both shapes
  or they break depending on which mngr binary answered. (The workspace `uv run
  mngr` is the one that loads the pi-coding plugin; see the `uv run mngr` hole.)
- **`mngr destroy` needs `--force` for a running agent** and its default prompt
  is interactive (`[y/N]`), so scripted teardown needs `echo y | ... --force`.
  Worth knowing if you script spawning/teardown (the build journal's spawner does).

## Publication history

This inspiration's changelog: what each published version changed. The PUBLISHER
appends one entry per version (newest last); earlier entries are never rewritten.
This is distinct from "Adaptation history" below, which is the ADOPTERS' log.

### v1 (2026-08-10) -- first published: GLM-5.2 pi-coding agent + Foreman web UI + Node 22 auto-provisioning

### v2 (2026-08-14) -- manifest-instruction update; shipped tree now includes the smoother-adoption fixes + the skills-preload spawn script

The shipped tree on `main` carries the four `smoother-adoption` adoption fixes
(env.d unit now installs the pi CLI -- fixes the latent `Cannot find module
.../dist/cli.js` crash on fresh adoption; pi-console reports the real `openrouter`
provider; an opt-in latchkey OpenRouter auth path; and a `SUGGESTIONS.md`
writeup), plus this `docs/build-journal/` historical record. The manifest is
updated to match: "How it works" notes the env.d unit installs pi itself,
Prerequisites documents the opt-in latchkey path, the recipe's `include` list
adds the two latchkey paths (`1160-pi-openrouter-latchkey.sh`, the
`openrouter_latchkey_proxy` service) so the opt-in feature actually ships to
adopters (its supervisord program is `autostart=false`, so it stays off until
the adopter opts in), and the skills-preload fix ships as
`system/scripts/spawn_glm_pi_agent.sh` (creates the agent `--from` the
workspace so the Minds skills load -- the fix for the "pi agents have no skills"
symptom from the build journal). Holes adds the skills-load-from-worktree gotcha
(now pointing at the shipped script), the `uv run mngr` footgun, the GLM-5.2
self-misidentification note, the pi-console redundancy, the `mngr list --format
json` shape difference, and the `mngr destroy --force` note.

## Adaptation history

Each mind that adapts this inspiration appends one dated entry below. Earlier
entries are never rewritten.
