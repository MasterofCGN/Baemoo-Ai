# CGN AI System — Technology Stack Decisions

Status: proposed baseline. Versions are not locked until dependency/runtime tests pass.

## 1. Selection criteria
Portability, open standards, low initial cost, self-hostability, mature ecosystem, security controls, measurable performance and ability to replace one component without redesigning the platform.

## 2. Recommended baseline
| Layer | Initial choice | Reason | Scale/replacement path |
|---|---|---|---|
| Existing API | Keep FastAPI/Python; refactor into modules | Already used by repository; avoids a needless rewrite | Split services only on measured need |
| Web client | Keep existing PWA during hardening | Preserve current UI and install path | Typed React/Next client later, sharing the API |
| Database | PostgreSQL | Transactional source of truth, mature security and indexing | Managed or self-hosted PostgreSQL |
| Vector retrieval | pgvector initially | Fewer services; access policy remains near source records | Qdrant or specialized index after benchmarks |
| Agent orchestration | LangGraph candidate behind CGN AI System workflow interfaces | Stateful graphs, checkpointing and human-in-loop | Adapter contract keeps replacement possible |
| Model gateway | CGN AI System-owned provider-neutral gateway; LiteLLM adapter optional | Keeps policy and sovereignty inside CGN AI System | Vercel AI Gateway optional hosted adapter |
| Provider API | Existing adapters initially; standardize streaming and capability contracts | Current v2 already supports several providers | Add providers through conformance tests |
| Data ingestion | Python pipeline with pluggable parsers/embeddings/rerankers | Separates parsing, chunking, indexing and citation | External parser or vector service if useful |
| Training | Hugging Face Transformers + PEFT + TRL | Open ecosystem for model loading, LoRA/QLoRA and preference tuning | Distributed training on dedicated GPU workers |
| Inference | vLLM for supported GPU server workloads | OpenAI-compatible model serving and multi-GPU options | Multiple serving backends via adapter |
| Queue | Postgres-backed durable state first; Redis/Valkey when concurrency requires | Avoid premature state stores | Dedicated queue/workflow infrastructure later |
| Artifact storage | Filesystem in development; S3-compatible object store in deployment | Portable interface for models/datasets/media | MinIO-compatible private or cloud storage |
| Experiment/LLM tracing | MLflow | Experiment records, model artifacts and GenAI tracing/evaluation | Exportable tracking metadata |
| Observability | OpenTelemetry conventions + structured logs | Provider/framework neutral telemetry | Prometheus/Grafana/Datadog adapters |
| Packaging | Docker Compose for local multi-service deployment | Existing repo has Docker support | Kubernetes only when justified |
| CI | GitHub Actions | Repo-native tests, security scan and build | Portable scripts for another CI provider |

## 3. Agent runtime decision
Do not write a one-off swarm framework. Define CGN AI System-owned interfaces for Workflow, AgentProfile, DispatchEnvelope, ToolGrant, ExecutionRecord and AgentReturn. Use LangGraph initially for durable graph orchestration, subject to a spike verifying current APIs, persistence backend, licensing and restart recovery. LangGraph is an open-source framework for controllable stateful multi-agent workflows and human-in-the-loop; persistence requires a configured checkpoint backend.

Vercel eve is an optional route when a project explicitly chooses the Vercel durable-agent runtime. It is not the mandatory core for a sovereignty-first portable platform.

## 4. Gateway decision
CGN AI System owns model selection policy, tenant/agent authorization, budgets and audit records even if an external proxy is used. LiteLLM can be evaluated as a self-hosted multi-provider proxy with provider/model budget controls; inspect licensing because some advanced budget features may be enterprise-only. Vercel AI Gateway can be an optional hosted gateway, but CGN AI System must support direct providers and self-hosted routes too.

## 5. Model creation stack
- Model catalog with license, architecture, parameters, tokenizer, context, modalities, quantization, hardware requirements, source URL, checksum and approval status.
- Transformers for model/tokenizer loading and training.
- PEFT for LoRA/QLoRA adapter training.
- TRL for supervised fine-tuning and preference optimization when justified.
- Evaluation datasets and harness must be versioned before training.
- Large-scale foundation pretraining is a separate research program needing licensed data, compute, distributed training engineering and significant budget. It is not an MVP promise.

## 6. Storage and compute topology
- PostgreSQL stores users, organizations, projects, jobs, permissions, conversations metadata, memory/knowledge metadata, model registry, approvals, audit events and usage ledger.
- Object storage holds documents, datasets, checkpoints, adapters, model files, media and evaluation outputs.
- pgvector holds embeddings linked to source and tenant metadata; retrieval is tenant-filtered and authorization-aware.
- Queue messages carry IDs/references, not secrets or unbounded document payloads.
- GPU workers advertise capability; scheduler selects workers without assuming the user's laptop is a training cluster.

## 7. Decision gates before locking dependencies
1. Read current official docs and supported version ranges.
2. Build a minimal spike on the chosen Python version.
3. Test Windows and Docker Linux developer flows.
4. Test PostgreSQL RLS and tenant isolation.
5. Test model routing, usage normalization and budget enforcement.
6. Test workflow resume after process restart.
7. Benchmark one small local model and one remote provider.
8. Confirm licenses, dataset rights and redistribution conditions.

## 8. Sources to verify at implementation time
- LangGraph: https://www.langchain.com/langgraph
- LiteLLM: https://docs.litellm.ai/docs/
- Transformers: https://huggingface.co/docs/transformers/
- PEFT: https://huggingface.co/docs/peft/
- TRL: https://huggingface.co/docs/trl/
- vLLM: https://docs.vllm.ai/
- MLflow GenAI: https://mlflow.org/docs/latest/genai/
- Supabase/Postgres: https://supabase.com/docs/guides/database
- Vercel AI Gateway: https://vercel.com/docs/ai-gateway

No dependency version is asserted by this document. Confirm current releases and compatibility immediately before installing.
