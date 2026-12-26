# BaeMoo AI Cloud Web Runtime

## Deployment target
- Vercel static site rooted at `static/`.
- Supabase project: `rvowqkyxcjxvkwecdpux`.
- Browser uses the Supabase publishable key and Supabase Auth session only.
- Chat and provider operations are handled by the `cgn-ai-gateway` Edge Function.
- Provider credentials are stored in Supabase Vault; browser code never receives decrypted credentials.

## First-use setup
1. Open the deployed BaeMoo AI URL.
2. Create an account or sign in using the workspace owner's email.
3. Confirm the email if Supabase Auth requests it.
4. Open API / Connectors and save one provider key and model ID.
5. Test the provider, then use Command Center.

## Continuous runtime
Supabase pg_cron schedules the workflow tick, worker dispatch, and stale-job recovery. The runtime worker and AI gateway are separate: the worker processes durable automation jobs; the gateway serves authenticated interactive model requests. The browser is not required to remain open for scheduled workflows.

## Supported cloud chat providers
OpenAI, Anthropic Claude, Google Gemini, DeepSeek, and OpenRouter. The connection currently stores one allowed model per provider connection. Chat history and token usage are workspace scoped in Supabase.

## Safety boundaries
- API keys are written to Vault by a server-side RPC available only to service_role.
- Edge Function validates the Supabase user session and workspace membership.
- Provider endpoints are fixed allowlisted URLs; arbitrary custom URLs are not accepted.
- No arbitrary shell/code execution or outbound webhook side effects are enabled.
- Estimated monetary cost is recorded as 0 until a provider pricing catalog is implemented; token counts are real provider-reported usage.

## Hosting note
This is a preview deployment on Vercel. Production release and custom domain are separate approval steps. Supabase Free projects may pause after a period of low database activity; Vercel static hosting does not keep a paused database awake.
