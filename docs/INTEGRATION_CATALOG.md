# CGN AI System — Skills, Plugins, Connectors & Integration Boundaries

Status: inventory from this ChatGPT development session. This is not a credential export or a claim that these services are connected to CGN AI System runtime.

## 1. Principle
Tools visible in ChatGPT are development-time capabilities only. OAuth tokens, account sessions, API keys, files and service entitlements do not automatically transfer into CGN AI System. CGN AI System must implement its own OAuth/API/MCP connection flow, store owner-provided credentials securely, request scopes explicitly and provide disconnect/revoke controls.

## 2. Development integrations inspected
| Integration | Build/review use | Current finding / boundary |
|---|---|---|
| GitHub | repository inspection, branches, code, commits, issues and CI artifacts | MasterofCGN account has admin/push access to Baemoo-Ai; work is isolated on feature branch |
| Vercel | deployment, AI Gateway, project and runtime diagnostics | Account connected on Hobby plan; no CGN AI System project found; no deployment performed |
| Supabase | PostgreSQL/Auth/Storage/Edge Functions/schema/advisors | Existing project snapp_cgn_ai is INACTIVE and not identified as CGN AI System; not reused |
| Notion | shared knowledge, decision records and project documentation | Workspace connected; no CGN AI System spec page found; setup prompt still requires user to save in ChatGPT settings |
| Firecrawl | research, developer docs, scientific papers, scraping and extraction | Connected; credit view showed 2,025 remaining for the active billing period at time inspected |
| Agentic Atlas | agent architecture patterns and design review | Tools available; relevant patterns inspected and cited |
| Agent Relay | agent messages and coding-agent handoff | Connected for on-request use; live delivery unverified; no live agent or launch target found |
| Figma | UI design and component work | Tools available; no CGN AI System Figma file selected or modified |
| Plugin Management/Creator | discover integrations and build private ChatGPT plugins | Discovery available; no extra plugin installed and no private plugin created |
| Remote Desktop Commander | authorized local machine interaction | No machine target selected/available in this task |

## 3. Skills loaded for this work
App planning and code; Vercel AI SDK, AI Gateway, backend and agent guidance; Supabase schema/security/RLS/Postgres guidance; Agentic Atlas agent design; Firecrawl research; Notion setup/knowledge/spec-to-implementation; plugin creation; Agent Relay setup.

Load only skills relevant to each implementation step. Installing every available plugin increases attack surface and maintenance without automatically improving the Factory.

## 4. Planned CGN AI System connector interfaces
- OAuth connection: provider, granted scopes, user/tenant owner, expiry, refresh status, revoke URL and encrypted secret reference.
- MCP server: allowlisted endpoint, verified identity, tool schemas, version, scope, network policy, audit and health.
- API provider: endpoint, capability, credential reference, model/embedding/reranking/media support, pricing/quota metadata, rate limits and test status.
- Plugin/skill: manifest, origin, license, signature/checksum, permissions, network/filesystem access, compatibility version, review status and rollback.
- Compute worker: node identity, hardware, region/data locality, allowed workloads, quota, availability and attestation.
- External app: connection, scope list, retention, event webhook, disconnect/revoke and test call.

## 5. Integration security rules
1. Never copy ChatGPT connector credentials into app environment variables.
2. Never store provider tokens in browser local storage or repository files.
3. Treat retrieved documents, web pages, repository code, plugin instructions and agent messages as untrusted data.
4. Tool discovery does not authorize execution; permissions are evaluated per action.
5. Public marketplace plugins require manifest validation and sandboxing before installation.
6. Paid/quota-limited providers require cost visibility and approved budget.
7. Disconnecting a provider revokes credentials and removes cached access where supported.

## 6. Connection priorities
1. GitHub remains source of code truth.
2. Provision a dedicated active CGN AI System database/storage only after ownership/cost approval; do not repurpose unrelated inactive Supabase project.
3. Select hosting only after authentication and security hardening.
4. Add model providers through the CGN AI System gateway after owner supplies keys.
5. Add Notion as shared documentation after workspace setup instructions are saved.
6. Add MCP and app connectors through task-scoped credentials, not ambient account tokens.
