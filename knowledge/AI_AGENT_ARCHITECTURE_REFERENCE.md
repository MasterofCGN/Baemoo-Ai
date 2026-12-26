# AI Agent Architecture Reference for BaeMoo AI

## Source basis
Synthesized from the user-uploaded `BuildingApplicationsWithAIAgents-main.zip` README and its inspected file tree, plus the user's Unified Master Skills and UPGRADE V4 documents. The companion repository has no LICENSE file in the supplied archive; do not copy its code into a public repository until licensing is clarified.

## Reusable patterns identified

### 1. Scenario-first, framework-independent design
Keep each business scenario defined independently from its execution framework. A scenario specification should define:
- user goal and actors;
- inputs and preconditions;
- workflow and decision points;
- expected outputs;
- failure and recovery cases;
- evaluation examples and success criteria.

Then implement the same scenario through one or more agent runtimes. This avoids coupling product behavior to a single orchestration library.

### 2. Explicit orchestration and collaboration
The supplied examples include LangGraph and AutoGen implementations, A2A communication, MCP clients/servers, and multi-agent supply-chain workflows.

For BaeMoo AI:
- use a coordinator/planner for task decomposition;
- assign narrow, typed tasks to specialist agents;
- pass structured inputs/outputs rather than free-form hidden state;
- define timeouts, retry budgets, idempotency keys and cancellation;
- preserve provenance and execution traces;
- require human approval for consequential operations.

Do not create a swarm merely for appearance. Use multiple agents only when decomposition measurably improves quality, latency or parallelism.

### 3. RAG and skill selection
The archive includes graph-RAG and semantic/hierarchical skill-selection examples. The product architecture should separate:
- source ingestion and parsing;
- chunking and metadata;
- embeddings and lexical indexing;
- retrieval and reranking;
- policy/tenant filtering;
- citation rendering;
- retrieval evaluation.

Skill selection should be an explicit, inspectable decision with a reason, not an opaque model guess.

### 4. Memory
The archive contains short-term and semantic-memory examples and a memory-evaluation module. Keep conversation state, user-approved durable memory, and retrieved knowledge as separate stores with distinct retention and deletion semantics. Evaluate memory precision, recall, stale facts and cross-tenant leakage.

### 5. Evaluation before autonomy
The source includes AI-judge, batch evaluation, memory evaluation, metrics and distribution-shift examples. BaeMoo AI should use:
- deterministic unit/integration tests for tools and state transitions;
- golden task sets for each specialist;
- model-graded evaluations with human-audited samples;
- regression tests after prompt/model/retriever changes;
- safety and authorization tests;
- cost, latency and failure-rate budgets.

A model judge is a signal, not ground truth.

### 6. Observability
The source demonstrates Loki logging and OpenTelemetry/Tempo tracing. Use structured events and trace spans across planner, model, retrieval and tool execution. Redact secrets and minimize personal data. Observability must not become covert user tracking.

### 7. Fine-tuning
The source includes supervised fine-tuning, DPO and verifiable-reward RL examples. Treat these as research references, not a promise of low-cost training. Prefer prompt/RAG/tool improvements and evaluation first; fine-tune only when a stable dataset, measurable gap, rights to data and viable compute budget exist.

## Recommended BaeMoo AI execution pipeline

`Request → Intent/Policy Gate → Plan → Skill Retrieval → Context/RAG → Model Router → Agent Runtime → Tool Approval Gate → Tool Execution → Output Validation → Evaluation/Telemetry → Response`

Every stage should emit typed, auditable metadata. The policy gate and tool authorization layer must be independent from model-generated instructions.

## Engineering order
1. Complete the current Model Registry foundation and verify tests.
2. Implement provider/model routing with budget, timeout and fallback policies.
3. Implement a bounded single-agent runtime with typed tool contracts.
4. Add skill catalog and deterministic skill-selection tests.
5. Add document ingestion and hybrid RAG with citation provenance.
6. Add short-term and durable memory with explicit retention controls.
7. Add multi-agent coordination only for scenarios with measurable benefit.
8. Add eval gates, tracing, cost accounting and operational dashboards.
9. Add deployment hardening and tenant-isolation tests.

## Compatibility caveat
The uploaded sample requirements pin older LangChain/LangGraph versions. Do not copy these pins into production. Re-check current compatibility, security advisories and Python support before selecting dependencies.
