# CGN AI System — Security, Governance & Threat Model

Status: mandatory baseline before public hosting or multi-user production.

## 1. Security objectives
Confidentiality of provider credentials and user data; integrity of model, dataset, code and workflow artifacts; availability and recovery; tenant isolation; least privilege; traceability; safe autonomous operation; and auditable cost control.

## 2. Initial repository findings (v2.0)
These are code-review observations, not penetration-test findings:
- HTTP Basic authentication is enforced only if BAEBOO_ADMIN_PASSWORD is configured. Without it, application routes are not protected by the middleware.
- If BAEBOO_MASTER_KEY is unset, current code derives encryption from a fixed development fallback plus the repository path.
- Current SQLite settings/conversation/message tables are global and do not store user or tenant ownership. Conversation routes use numeric IDs without visible owner checks.
- The AI Agents UI contains role prompt presets, not a multi-agent tool runtime.
- The committed repository tree contains a large .venv/Lib/site-packages directory, creating repository hygiene and supply-chain concerns.

These items must be fixed or explicitly isolated before internet exposure.

## 3. Mandatory security controls
### Identity and authorization
- Require secure authentication outside local-only development. Prefer OIDC/OAuth-compatible login or a reviewed session implementation.
- Store users, organizations, memberships, roles, resource ownership and API keys server-side.
- Enforce authorization in every API operation and database query, not only in UI navigation.
- Initial roles: owner, admin, developer, researcher, operator, reviewer and viewer. Add ABAC attributes for classification, environment and operation risk.
- Deny by default. Agent tool grants are task-scoped, short-lived, revocable and narrower than the parent user's access.

### Secrets
- Production startup fails closed when master encryption key or secret backend is missing.
- Never use predictable fallback secrets in production.
- Encrypt provider keys at rest; support rotation and key version IDs.
- Never return secrets to the browser after save.
- Never log authorization headers, API keys, credentials, sensitive prompts or secret-bearing provider errors.
- Keep .env, DB files, backups, tokens and private keys out of Git.

### Data isolation
- Tenant-aware foreign keys and Row Level Security for shared database tables.
- Separate private user memory from organization/team knowledge.
- Include tenant and policy metadata in every retrieval request; filter before ranking and before returning context.
- Prevent cross-tenant cache, vector, artifact and object-storage leakage.
- Retention, export, deletion and legal holds are explicit and auditable.

### Tool execution and sandboxing
- Untrusted code, browser actions, package installation and generated agents run in isolated sandboxes.
- Network egress is allowlisted per task; no ambient access to metadata endpoints, private networks or cloud credentials.
- Mount only declared workspace paths; enforce CPU, memory, time, storage and process limits.
- Scan dependencies, containers, model artifacts and plugin bundles; pin versions and record checksums.
- Require explicit capability grants for file writes, repository writes, network access and deployment.

### Autonomy and approvals
- R0 read-only: may execute automatically inside assigned scope.
- R1 reversible/idempotent: may execute with audit, rate limits and recovery plan.
- R2 external or costly: requires an approved budget/capability token (paid inference, cloud GPU, third-party extraction, external message).
- R3 irreversible/high impact: human confirmation immediately before execution (production deploy, public release, delete data, rotate/revoke credentials, purchases, grant permissions, destructive migration).
A general request to use all tools does not remove operation-specific approval requirements.

### Audit and incident response
- Append-only audit events for authentication, authorization, tool calls, dispatches, data reads/exports, budget checks, approvals, releases, model changes and admin operations.
- Include actor, tenant, task, capability, target, timestamp, correlation ID, result, side-effect class and artifact digest.
- Redact sensitive payloads by default.
- Provide kill switch for agents, workflows, credentials and deployment.
- Define backup, restore, incident triage, credential rotation, containment and post-incident review.

## 4. Required security tests
- Unauthenticated requests fail for every protected API path.
- User A cannot read/mutate User B's conversation, model, dataset, file, workflow or memory by changing IDs.
- Tenant A cannot retrieve Tenant B's documents through vector search or cache.
- Low-privilege roles cannot install plugins, view secrets, approve spend or deploy production.
- Missing/invalid master key blocks production startup.
- API keys are encrypted and absent from frontend source, browser storage and logs.
- Agents receive only granted tools and scopes; revoked grants take effect.
- Budget exhaustion blocks costly operations before the provider/worker call.
- Irreversible actions do not execute before approval.
- Sandbox escape, path traversal, SSRF, malicious archives and dependency confusion are rejected.
- Backup restore reproduces approved data and artifact metadata.

## 5. Security release gates
No public deployment until authentication and tenant authorization, RLS and isolation tests, production secrets, TLS, rate limiting, request limits, audit trail, backup/restore, dependency/container scans and a security review for exposed high-risk features are complete.

## 6. Recovery philosophy
Stage proposed artifacts. Validate before promotion. Discard/retry only if the run is pure, idempotent or isolated. Compensate reversible effects at their seam. For irreversible effects, approval comes before execution; post-hoc logging is not a substitute.
