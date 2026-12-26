# CGN AI System — Agent Runtime Contracts

Status: design contract for implementation. Any runtime (LangGraph, eve or custom workflow engine) must conform to CGN AI System-owned contracts.

## 1. Core entities
- AgentProfile: id, version, display name, purpose, system policy, allowed model capabilities, tool grants, required inputs, output schema, owner/tenant and lifecycle.
- WorkflowDefinition: id, version, graph/nodes, transition rules, retry/timeout policies, approval points, budget ceiling and input/output schema.
- DispatchEnvelope: unique id, parent execution id, tenant/project ids, goal, definition of done, context references, executor selection, capability license, budget, return contract, deadline, idempotency key and lifecycle owner.
- AgentExecution: status, timestamps, selected provider/model/effort, input digest, tool trace references, cost/usage, sandbox id and checkpoint reference.
- AgentReturn: status, summary, artifact references, evidence, checks, limitations, token/cost/latency, approval requests and next actions.
- ToolGrant: tool id/version, allowed operations, resource/network scope, max calls, expiry and risk class.
- ApprovalRequest: operation, target, diff/preview, risk class, expected cost, recovery plan, expiry, approver and decision.

## 2. Dispatch envelope — conceptual example
The request schema must contain:
- schema_version and dispatch_id
- parent_execution_id, tenant_id and project_id
- goal.objective and goal.definition_of_done
- world.references, world.as_of and world.constraints
- executor.provider, executor.model, executor.effort and executor.max_cost
- license.tools, license.filesystem, license.network_policy and license.risk_max
- return_contract.status_enum and required fields
- lifecycle.deadline, idempotency_key, on_cancel and owner

## 3. Return contract
A successful return is structured, not free-form prose. It includes:
- status: complete | partial | blocked | failed
- concise summary
- artifacts: URI, type, version, checksum and producing execution
- evidence: source URL/record id, retrieval time, publication time where known, supported claim and limitations
- checks: check id, deterministic/probabilistic/human, result and evidence pointer
- limitations: unresolved assumptions, missing data and scope exclusions
- usage: token counts where available, estimated/actual cost, latency and compute seconds
- approval_requests and proposed next_actions

The shared contract file is the sole source of truth for caller and worker. Add schema-compatibility tests whenever a field changes.

## 4. Workflow lifecycle
draft → validated → queued → running → waiting_approval or validating → completed | partial | blocked | failed | cancelled.
- Every transition has an authorized actor and event.
- Persist checkpoint and idempotency state before external effects.
- Resume from last valid checkpoint after worker restart.
- Cancellation propagates to children and sandboxes.
- Parent owns children and authorized side effects unless responsibility is explicitly transferred.
- Timeouts are bounded; stale jobs are reaped.
- Retries use idempotency keys and classified errors; never blindly retry non-idempotent actions.

## 5. Initial specialist profiles
- Architect: decomposition, architecture decisions and constraints.
- Researcher: source discovery, evidence extraction and citations.
- Data Engineer: ingestion, cleaning, lineage, quality and synthetic data.
- Model Engineer: catalog, training config, checkpoint packaging.
- Agent Engineer: tool schemas, workflows and skill packages.
- Software Engineer: implementation, tests, migrations and packaging.
- Security Reviewer: threat model, permissions, dependency and policy checks.
- Evaluation Engineer: test suite, benchmark and regression analysis.
- Release Engineer: artifact promotion, rollout, monitoring and rollback.
- Cost Controller: budget forecast and resource routing.
- Human Owner: approval and final authority.

Orchestrator creates only the roles needed. Small tasks should remain single-agent tasks. Parallel dispatch is justified only for independent work with separately verifiable results.

## 6. Context and cost discipline
- Pack only context required for the child's task.
- Reference large artifacts instead of copying all content; ensure the worker can resolve and is authorized to read them.
- Select model/effort tier explicitly per worker.
- Track orchestration overhead, cold start, model price, tool calls, retries and verification cost.
- Stop fan-out when aggregate cost exceeds expected value or approved budget.

## 7. Validation and recovery
- Deterministic checks first: schema, file existence, hash, tests, permissions and budget.
- Independent model review second, using explicit rubric and evidence.
- Human review for subjective quality or contract gaps.
- Producer agent must not be its only verifier.
- On failure: reject; re-dispatch only when safe; compensate reversible effects; escalate irreversible/ambiguous effects.
- Stage deliverables; do not modify production until gates pass.

Architecture reference: [LLM Dispatch](https://agentic-atlas.dev/nodes/llm-dispatch#model-and-claims), [Verification Asymmetry](https://agentic-atlas.dev/nodes/verification-asymmetry#model-and-claims), [Effect Discipline](https://agentic-atlas.dev/nodes/effect-discipline#model-and-claims) and [The Contract Keystone](https://agentic-atlas.dev/nodes/the-contract-keystone#model-and-claims-one-move-three-names).
