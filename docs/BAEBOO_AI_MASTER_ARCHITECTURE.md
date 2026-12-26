# CGN AI System — Universal Autonomous Intelligence Factory

Architecture baseline: foundation specification derived from owner-approved requirements 1–47 and delegated scope 48–60. Repository baseline: CGN AI System FullSystem v2.0. First model: BaeMoo AI. First model: BaeMoo AI. Status: specification, not a claim that all modules are implemented.

## 1. Mission
CGN AI System is a user-governed AI platform whose primary product is an AI Factory: it researches, designs, builds, fine-tunes, evaluates, packages, deploys, monitors and improves AI models, agents, applications and workflows. Chat is one client of the platform, not its architectural center.

The system must be provider-independent and portable. Hosted models are optional capabilities; the platform must remain able to run supported open-weight models and its own services on infrastructure selected by the owner. "Own model" means ownership of CGN AI System architecture, legally usable training data, checkpoints/weights created by the project, model registry, serving configuration and release process. It does not mean copying proprietary weights or private internals of third-party systems.

## 2. Design principles
1. Factory-first: capabilities are reusable building blocks that the Factory itself can use to build other systems.
2. Modular monolith first, separable services later: keep the deployment understandable until scale or isolation justifies splitting services.
3. Provider-neutral contracts for models, tools, embeddings, reranking, storage and compute.
4. Open standards before proprietary coupling: OpenAPI, MCP where appropriate, OpenTelemetry, OCI containers, PostgreSQL and portable model formats.
5. Free-first, not free-at-any-cost: prefer local/open-source/free tiers; show quota uncertainty and require approval before paid usage.
6. Evidence-driven quality: every generated artifact has a specification, provenance, reproducible tests, evaluation results and release record.
7. Human-governed autonomy: autonomous planning is allowed within granted capabilities; irreversible actions, public release, purchases, deletion, credential changes and production promotion require approval.
8. Tenant and data isolation at both authorization and database layers.
9. Portable deployment to local computer, private server, cloud VM or Kubernetes-capable environment.
10. Graceful degradation when model providers, GPU workers or external tools are unavailable.

## 3. Logical architecture
### A. Experience and control plane
- Web/PWA console in Thai and English: Command Center, AI Factory, Model Lab, Data Lab, Agent Control Room, Evaluation Center, Deployment Center, Knowledge Hub, Project Workspace, Usage and Governance.
- Optional Windows and Android clients are thin clients to the same authenticated API.
- Organization, team, role, resource quota, approval inbox, audit explorer and plugin catalog.
- The UI never holds provider secrets or privileged service credentials.

### B. Identity, policy and governance plane
- Authentication/session service and tenant-aware authorization (RBAC initially; ABAC attributes when needed).
- Capability grants for agents and tools: least privilege, short-lived, task-scoped.
- Policy engine, approval queue, budget guard, rate limits, data-classification rules, secret references, append-only audit events and emergency kill switch.
- Every external side effect is classified: read-only, idempotent, isolated/staged, compensatable or irreversible.

### C. Core Intelligence plane
- Conversation/assistant runtime, adaptive reasoning and task planner.
- Durable workflow/orchestration runtime.
- Multi-agent manager: role registry, team builder, dispatch, scheduling, result validation, retries and escalation.
- Memory services: working context, episodic records, semantic knowledge, procedural skills and governed long-term memory.
- Retrieval and citation service with source provenance, freshness, access control and limitations.

### D. AI connectivity plane
- CGN AI System-owned model gateway: normalized provider adapters, model capabilities catalog, routing, fallback, request limits, cost estimates, usage ledger and secret references.
- Optional external gateways (for example Vercel AI Gateway or LiteLLM) are adapters, never mandatory dependencies.
- Tool/MCP registry, plugin/skill registry, connector builder, schema validation, signed/versioned manifests and sandbox policies.
- Provider formats are adapters; no provider format is the canonical system contract.

### E. Universal AI Factory plane
- Requirements intake and architecture design.
- Data discovery, ingestion, licensing, PII classification, cleaning, deduplication, lineage, curation, synthetic data generation and dataset versioning.
- Model architecture/tokenizer experiments; open-weight import; fine-tuning (LoRA/QLoRA), distillation, SFT and preference optimization; pretraining only when compute and data scale justify it.
- Training scheduler and worker pool, checkpoint store, reproducibility manifest, model registry, benchmark/evaluation and release gates.
- Agent/skill builder; application/API generator; code workspace; build/test/security scans; container packaging.
- Inference/deployment manager, rollout, canary/champion-challenger, monitoring, feedback and rollback.
- Research/scientific workflows; multimodal production; later robotics and simulation integrations.

### F. Data and artifact plane
- PostgreSQL as transactional source of truth.
- pgvector initially for embeddings; external vector search (such as Qdrant) only when measured needs justify it.
- Object-storage abstraction for datasets, model artifacts, media, logs and backups (local MinIO-compatible or S3-compatible).
- Redis/Valkey-compatible queue/cache when needed; durable job state stays in workflow/database layer.
- Artifact registry for model, dataset, agent, plugin, application, evaluation report, container and release metadata.
- Encryption, retention policies, export/import, checksums, backups and tested restore procedures.

### G. Compute and runtime plane
- Control plane: lightweight API, metadata, scheduling and observability.
- Worker plane: CPU jobs, GPU inference, GPU training, data processing and isolated code/browser sandboxes.
- Scheduler routes by capability, hardware, latency, security, data locality, quota and approved budget.
- CPU fallback supports planning, retrieval and orchestration; large training/inference requires suitable GPU capacity.
- vLLM is a candidate serving runtime for supported GPU deployments, not a requirement for the low-resource local client.

## 4. Reference execution flow
1. User submits goal and constraints.
2. Intake creates a typed project brief and definition of done.
3. Planner selects capabilities, model tiers, tools and agent roles.
4. Policy engine checks data access, permissions, budget and side-effect class.
5. Orchestrator dispatches bounded tasks with explicit inputs, model/effort selection, tool license, return contract and lifecycle owner.
6. Agents execute in isolated workspaces. Research agents return evidence; builders return artifacts; reviewers return tests and evaluation results.
7. Independent validators check schemas, tests, provenance, security and evaluation thresholds.
8. Failed work is rejected, safely retried, compensated or escalated. It is not promoted because an agent says it is finished.
9. Accepted artifacts are registered and staged.
10. Human approval gates production deployment, paid compute, public release and irreversible operations.
11. Release manager deploys, monitors and can roll back.
12. Feedback becomes a proposed dataset/skill/model improvement only after privacy, license, quality and approval checks.

## 5. Agent handoff contract
Every dispatch defines:
- Goal: objective and measurable definition of done.
- World: required context, source pointers, freshness, permissions and constraints.
- Executor: chosen model/provider/effort tier and budget ceiling; never silently inherit an expensive model.
- License: allowed tools, scopes, network access, file paths and maximum side effects.
- Return: typed status, artifacts, evidence, validation results, limitations and next actions.
- Lifecycle: parent/child ownership, timeout, cancellation, idempotency key, cleanup, retry and escalation behavior.

A dispatch is not permission to execute every tool available to the platform. An agent receives only capabilities explicitly granted for that task.

## 6. Deployment topology
- Developer/local: web UI + API + SQLite only for single-user development; no large-model training on constrained hardware.
- Starter hosted: web/API + managed PostgreSQL + private object store + external model APIs under strict usage limits.
- Private AI node: self-hosted model runtime and GPU workers connected through authenticated job APIs.
- Scale-out: separate orchestration, queue consumers, retrieval, model serving, training workers and observability only as metrics require.
- Production requires TLS, backups, restore drills, secrets management, tenant policies, logging, alerting and incident procedures.

## 7. Architecture acceptance criteria
- No provider secret in frontend code, local storage, Git, build logs or agent context.
- Every protected API verifies identity, tenant membership, role and resource ownership.
- Every agent tool call is policy checked and auditable.
- Every generated model/application has provenance and a versioned evaluation report.
- Every paid operation is blocked without an active approved budget.
- Every irreversible action is gated before execution.
- Backups can be restored in a test environment; data exports are portable.
- Core APIs and workflows survive one external provider being unavailable.
- Local control-plane operation does not require GPU hardware.
- Delivery status distinguishes planned, implemented, tested and production-verified.

## 8. Agent-system design references
Use bounded dispatches only where work is separable and the child working set is materially larger than the required conclusion. Dispatch cost and reduced visibility must be budgeted. See [Subagent Offload — Use when](https://agentic-atlas.dev/nodes/subagent-offload#use-when) and [Consequences and tradeoffs](https://agentic-atlas.dev/nodes/subagent-offload#consequences-and-tradeoffs).

Use explicit executor selection and typed request/return contracts. Scheduling (serial, parallel, or no join) is a separate decision. See [LLM Dispatch — Model and claims](https://agentic-atlas.dev/nodes/llm-dispatch#model-and-claims).

Validation should be performed by a separate checker: deterministic tests first, then independent model review, panel review and human gates for semantic residue. See [Verification Asymmetry — Model and claims](https://agentic-atlas.dev/nodes/verification-asymmetry#model-and-claims).

Classify side effects before execution; stage changes, make safe operations idempotent, and obtain approval before irreversible effects. See [Effect Discipline — Model and claims](https://agentic-atlas.dev/nodes/effect-discipline#model-and-claims).

Contracts must make checking and recovery explicit. Prose instructions alone do not enforce behavior. See [The Contract Keystone — Model and claims](https://agentic-atlas.dev/nodes/the-contract-keystone#model-and-claims-one-move-three-names).

---
Status: architecture specification. Implementation is tracked in BUILD_ROADMAP.md.
