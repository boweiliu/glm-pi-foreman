// pi extension: route the built-in "openrouter" provider through the local
// latchkey relay (system/services/openrouter_latchkey_proxy).
//
// Provisioned into ~/.pi/agent/extensions/ by
// system/scripts/env.d/1160-pi-openrouter-latchkey.sh, which the plugin then
// symlinks into every pi agent's config dir. It repoints OpenRouter's endpoint
// at the relay so GLM-5.2 requests authenticate through the user's latchkey
// OpenRouter grant instead of a raw API key baked into the agent. The relay
// strips pi's Authorization header and injects the gateway credentials
// server-side; pi keeps its full OpenRouter model catalog, only the endpoint
// changes. A dummy OPENROUTER_API_KEY still satisfies pi's provider auth check
// (the relay discards it).
const RELAY_BASE_URL =
  process.env.OPENROUTER_LATCHKEY_RELAY_URL || "http://127.0.0.1:8085/v1";

export default function (pi) {
  pi.registerProvider("openrouter", { baseUrl: RELAY_BASE_URL });
}
