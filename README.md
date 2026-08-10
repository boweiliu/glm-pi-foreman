# GLM-5.2 pi agent with Foreman web UI

A working GLM-5.2 coding agent running through OpenRouter (no Claude credits) with a web UI to drive it -- Foreman for the live agent dashboard/chat/terminal, pi-console for a lightweight polling chat, with Node 22 auto-provisioned on boot.

Running a coding agent normally burns Claude credits. Creating a mind from this
snapshot instead stands up a coding agent that runs on GLM-5.2 through OpenRouter,
along with a web UI to drive it -- no terminal required. First boot provisions
the Node 22 runtime the agent needs and registers the agent type, so
`uv run mngr create <name> pi-coding -- --provider openrouter --model z-ai/glm-5.2`
works out of the box. You get two tabs: **Foreman**, a live control panel with an
agent list, chat transcripts, and a real in-browser terminal for any agent; and
**pi-console**, a lightweight polling chat console. You supply your own OpenRouter
API key; nothing else is needed.

This repository is a published **minds inspiration**: a clean, bootable
snapshot of the apps and features a mind built, ready to adapt into your own.
It is NOT the generic workspace template -- it is this specific project.

## Use it

- **Create a new mind from it:** point a new minds workspace at this repo's
  URL. On first boot the mind reads the inspiration and helps you connect your
  own accounts and adapt it.
- **Bring it into an existing mind:** run `/use-inspiration <this repo's URL>`.

## What's inside

- **GLM-5.2 pi agent with Foreman web UI** -- [`inspiration-glm-pi-foreman.md`](inspiration-glm-pi-foreman.md) (published now)

Each `inspiration-<slug>.md` is the full manifest for that inspiration: what
it is, how it works, the prerequisites it needs, and how to adapt it.
