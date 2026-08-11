# openrouter-latchkey-proxy

A tiny local OpenAI-compatible relay that lets pi coding agents reach GLM-5.2 on
OpenRouter through the user's **latchkey** OpenRouter grant, with no raw API key
in the agent.

## Why

pi's OpenAI-compatible client always sends an `Authorization: Bearer <key>`
header. The latchkey gateway injects the real OpenRouter credential server-side
and rejects requests that carry their own `Authorization` (two collide -> HTTP
400). So pi cannot hit the gateway directly.

This relay bridges the gap. pi points at `http://127.0.0.1:8085/v1` with a
throwaway key; the relay drops that `Authorization`, adds the two
`X-Latchkey-Gateway-*` headers, and forwards to
`<gateway>/gateway/https://openrouter.ai/api/v1/...`. SSE streams pass straight
through.

## Pieces

- `proxy.py` — the relay (stdlib only; run directly by supervisord as
  `[program:openrouter-latchkey-proxy]`, 127.0.0.1:8085, internal, no tab).
- `pi_extension/openrouter_latchkey.js` — pi extension that repoints pi's
  built-in `openrouter` provider at the relay. Installed into
  `~/.pi/agent/extensions/` by `system/scripts/env.d/1160-pi-openrouter-latchkey.sh`;
  the mngr_pi_coding plugin then symlinks it into every pi agent.

## Config

Gateway credentials are read from `data/.secrets/latchkey_gateway.env`
(gitignored), with keys `LATCHKEY_GATEWAY`, `LATCHKEY_GATEWAY_PASSWORD`, and
`LATCHKEY_GATEWAY_PERMISSIONS_OVERRIDE`. The permissions-override JWT carries no
expiry; if the OpenRouter grant is revoked or the permissions file it points at
is removed, refresh that env file (re-run the OpenRouter latchkey permission
request and rewrite the three values) and restart the service.

## Creating a GLM-5.2 agent

```
uv run mngr create <name> pi-coding --from <repo> --env OPENROUTER_API_KEY=relay-local-unused \
  --yes -- --provider openrouter --model z-ai/glm-5.2
```

The dummy `OPENROUTER_API_KEY` only satisfies pi's provider check; the relay
discards it and supplies the real credential via latchkey.
