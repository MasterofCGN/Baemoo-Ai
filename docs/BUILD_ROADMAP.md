# CGN AI System — Build Roadmap & Release Gates

Baseline: existing v2.0 preserved on main. Work starts on baeboo-ai-factory-foundation.  
Status labels: Planned / In progress / Implemented / Tested / Verified in deployment. A document or stub is not a completed feature.

## Phase 0 — Repository and security baseline
Objective: make the current application a safe starting point.
- Preserve v2.0 and use reproducible feature branches.
- Remove the committed development virtual environment in a reviewed cleanup; do not blindly delete user data.
- Repair .gitignore for .venv, environment files, DBs, caches, artifacts and secrets.
- Harden startup: production fails if strong master key or authentication is missing.
- Replace global data access with authenticated owner/tenant-scoped repositories.
- Add tests for authentication, ownership, encryption, request validation and archive safety.
- Add CI: lint, tests, dependency scan and container build.
Gate: unauthenticated and cross-user access tests fail closed; local dev remains usable.

## Phase 1 — Core Platform Foundation
Objective: turn the single-file v2 backend into an extensible platform without breaking the PWA.
- Modular app: config, API routers, identity, database, providers, conversations, usage, audit and policy.
- PostgreSQL schema with tenant/user/resource ownership; SQLite remains optional for development only if test parity permits.
- Authentication/session, owner/admin roles, secret abstraction, migrations and backup.
- Internal provider interface, model capability catalog, streaming contract and cost/usage ledger.
- Command Center shell and health/diagnostics.
Gate: provider conformance, multi-user isolation, migrations and backup/restore tests.

## Phase 2 — Core Intelligence and Knowledge
- Conversation summaries and governed memory types.
- Document ingestion, parsers, chunking, embeddings, access-aware retrieval and citations.
- Research workflows with source dates, source quality and factual verification.
- Thai/English and multilingual retrieval tests.
Gate: retrieval/citation evaluation, tenant isolation and memory opt-out/delete tests.

## Phase 3 — Agent Runtime and Workforce
- Agent profile and tool registry.
- Durable workflow state/checkpoints and explicit dispatch/return contracts.
- Multi-agent planning, bounded fan-out, parallel independent research and reviewer agents.
- Tool grants, sandboxing, retries, cancellation, human approval and cost cap.
- Agent Control Room showing run graph, state, logs, artifacts and approvals.
Gate: restart/resume, duplicate invocation, tool permission and approval-bypass tests.

## Phase 4 — AI Factory Core
- Model and dataset registry with license/provenance/checksum.
- Training manifests, LoRA/QLoRA fine-tuning, experiment tracking and model evaluation.
- Model serving adapter, inference endpoints, benchmark and release gate.
- Skill/agent builder and software/application generation pipeline.
Gate: reproduce a small approved fine-tuning experiment, compare baseline and prove rollback/provenance.

## Phase 5 — Compute, Safety and Operations
- Compute worker registration and capability scheduling.
- Queue, retries, capacity forecasting, GPU utilization and workload priorities.
- Budget guard, observability, immutable audit trail, scans and incident plan.
- Object storage, multi-location backup and disaster-recovery exercise.
Gate: budget enforcement, restore drill, worker failure recovery, resource limits and kill switch.

## Phase 6 — Universal Modules
Add only when prerequisites and validation are ready: multimedia, API/connector factory, marketplace, collaboration, scientific discovery, digital twin/simulation, robotics/physical AI, advanced multimodal and global deployment.
Gate: each module has independent tests, safety/license review and supported deployment target.

## Phase 7 — Continuous Evolution
- Regression datasets, benchmarks, champion/challenger and experiment tracking.
- Proposed skill/model/workflow changes in isolated branches.
- Independent review, human promotion approval, rollback and audit.
- Continuous research and roadmap prioritization.
Gate: no autonomous production promotion; every change reproducible and reversible or explicitly approved.

## Priority order
P0: security, repo hygiene, tests and modular API.  
P1: PostgreSQL, tenant-aware identity and provider gateway.  
P2: knowledge/RAG, memory and evaluation.  
P3: durable agent runtime and tools.  
P4: model/data factory and training jobs.  
P5: hybrid GPU compute, advanced multimodal, scientific/robotics modules.

## Explicit non-goals for early release
- Pretraining a frontier-scale foundation model.
- Training on arbitrary scraped data without license/provenance review.
- Public agent marketplace without sandboxing and supply-chain verification.
- Paid cloud/model use without an approved budget.
- Treating menu items or placeholder screens as completed features.
