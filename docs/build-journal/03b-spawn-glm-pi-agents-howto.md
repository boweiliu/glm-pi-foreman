---
source_repo: boweiliu/bowei-thoughts
source_path: working-sessions/222-spawn-glm-pi-agents-script-and-session-doc/spawn-glm-pi-agents.md
pulled: verbatim
modifications: none
---

# Spawning glm-pi agents

A **glm-pi agent** is a mngr `pi-coding` agent type running the
[Pi](https://github.com/earendil-works/pi) coding harness against the
`z-ai/glm-5.2` model over OpenRouter. This doc is the short version; the
mechanics are encoded in `system/scripts/spawn_glm_pi_agent.sh` so you don't
have to remember them.

## TL;DR

```bash
# from the workspace root
system/scripts/spawn_glm_pi_agent.sh glm-pi5        # explicit name
system/scripts/spawn_glm_pi_agent.sh               # auto-name: next free glm-pi-<n>
```

The new agent shows up in `mngr list` immediately and in foreman within ~10s.

## What the script does

The single incantation that works on this box:

```bash
uv run mngr create <name> pi-coding \
  --pass-env OPENROUTER_API_KEY \
  --no-connect \
  -- --provider openrouter --model z-ai/glm-5.2
```

- **`uv run mngr`, not bare `mngr`.** The `mngr` on PATH (`/root/.local/bin/mngr`,
  v0.2.17) does *not* load the `pi_coding` plugin and rejects `pi-coding` as an
  unknown agent type. `uv run mngr` from the workspace root loads
  `imbue-mngr-pi-coding` (enabled) and works. This is the most important detail
  and the easiest to forget.
- **`--pass-env OPENROUTER_API_KEY`** carries the OpenRouter key into the agent's
  environment. The script loads it from `data/.secrets/openrouter.env` if not
  already set in your shell.
- **`--no-connect`** leaves the agent detached (no tmux attach). It starts in
  `WAITING` state — running, idle, ready for a first message.
- **Everything after `--`** is passed straight to the `pi` command: the provider
  and model id.

## Prerequisites

- **The `pi_coding` plugin** must be installed and enabled. Check with
  `uv run mngr plugin list | grep pi_coding` — it shows `true` on this box.
- **An OpenRouter API key** in `data/.secrets/openrouter.env`
  (`OPENROUTER_API_KEY=sk-or-v1-...`). The script loads it automatically.
  Pi also shares `~/.pi/agent/auth.json` into each agent (the plugin's
  `sync_auth` default), so a `/login` in any pi agent propagates to the rest.
- **The `pi` CLI** installed (`npm install -g @earendil-works/pi-coding-agent`).
  The plugin verifies/installs it during provisioning.

## Configuring the agent

- **Type:** `pi-coding`
- **Host / provider:** `local` (same `workspace-1` host as the other agents)
- **Model:** `z-ai/glm-5.2` via `openrouter`
- **Branch:** a fresh `mngr/<name>` branch is created in the workspace git tree

Tunables (transcript capture, resume, version pin, etc.) are the pi-coding
defaults — see `system/vendor/mngr/libs/mngr_pi_coding/README.md` for the full
table. To make a reusable variant without retyping provider/model, add a custom
agent type to mngr config:

```bash
uv run mngr config edit
```
```toml
[agent_types.glm_pi]
parent_type = "pi-coding"
cli_args = "--provider openrouter --model z-ai/glm-5.2"
```
then `uv run mngr create <name> glm_pi`.

## Verifying

```bash
uv run mngr list | grep glm-pi
uv run mngr transcript <name>     # render the conversation
uv run mngr connect <name>        # attach to its tmux pane
```

In foreman (the web remote control), the new agent's card appears on the home
page within one discovery poll (~10s). Foreman has no create command of its
own — it only views/controllers agents created via `mngr create`.

## Destroying an agent

```bash
echo "y" | uv run mngr destroy --force <name>
```

`--force` is needed because the agent is running. Destroying preserves
transcripts/session by default (the plugin's `preserve_on_destroy` setting).

## Troubleshooting

- **`Unknown agent type 'pi-coding'`** — you used the bare `mngr`. Run via
  `uv run mngr` from the workspace root instead.
- **`OPENROUTER_API_KEY is empty`** — the secrets file is missing or you're not
  in the workspace root. The script resolves the key path relative to the
  script location, so it works from any cwd.
- **Agent starts but model errors** — confirm the model id `z-ai/glm-5.2` is
  still valid on OpenRouter; model slugs change. Check `pi`'s output via
  `uv run mngr connect <name>`.
