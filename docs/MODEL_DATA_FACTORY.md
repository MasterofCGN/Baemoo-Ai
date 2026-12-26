# CGN AI System — Model & Data Factory

Status: implementation blueprint. This document does not authorize any model-training job.

## 1. Product boundary
The Model Factory creates reproducible model artifacts and deployable model services. The Data Factory creates legally usable, quality-controlled and versioned datasets. Pipelines are separate but linked through explicit dataset/model versions and lineage.

## 2. Model catalog
Each entry records canonical name, upstream source, license and redistribution/derivative restrictions, publisher, revision, URL/checksum, architecture, tokenizer, parameters, modalities, context length, precision/quantization, hardware requirements, training lineage, safety/evaluation report, limitations, owner and approval state.

Do not import or train on data/model weights without checking license and provenance.

## 3. Model creation lifecycle
discover → license review → acquire → verify checksum → inspect hardware → baseline evaluation → configure experiment → train/fine-tune → validate → package → register → stage → approve → deploy → monitor → rollback/retire.

Capability ladder:
1. API and open-weight model integration.
2. Prompt/system configuration and retrieval augmentation.
3. LoRA/QLoRA fine-tuning of an approved base model.
4. Distillation and domain model development.
5. Custom architecture/tokenizer and small-scale pretraining research.
6. Foundation model pretraining only after data, compute, engineering, evaluation and funding plans are proven.

A checkpoint is not automatically a safe or useful release. It must pass comparable evaluation and security/license review.

## 4. Training job manifest
Every job defines base model id/revision; dataset version and license evidence; training method/hyperparameters; worker image and dependency lockfile; hardware/VRAM/storage needs; estimated and maximum approved cost; random seeds; logs; checkpoint/resume policy; validation dataset and thresholds; artifact output and checksum.

Training workers are separate from web/API control plane. Queue enforces concurrency, quota, cancellation, timeouts and checkpoint cleanup. GPU workers are registered by capability; local UI hardware is not assumed to be a training cluster.

## 5. Data lifecycle
discover → permission/license review → ingest → malware/type check → classify PII/sensitivity → parse → normalize → deduplicate → quality score → split → version → publish to approved consumers.
- Keep source id, URL, timestamps, retrieval method, license, attribution, checksum, transformations and retention rules.
- Separate raw, normalized, curated, synthetic, training, validation and evaluation datasets.
- Prevent evaluation/test leakage into training.
- Deduplicate using documented exact and semantic thresholds.
- Synthetic data carries an origin label and generator/version provenance.
- Minimize PII; exclude it from public training by default.

## 6. Evaluation baseline
Version and preserve evaluation datasets. Include task success, answer faithfulness, reasoning/coding/math/domain tests, retrieval recall/precision and citation support, hallucination checks, tool selection/arguments, prompt-injection resistance, tenant/data leakage and secret exfiltration, latency, throughput, memory/GPU usage, token/cost, Thai/English performance and regression against prior baselines.

A release report records model, dataset, harness, hardware, seed, commit, metrics, failures and approvals.

## 7. Serving and deployment
- Registry states: imported, experimental, validated, staged, production and retired.
- Inference adapters expose a stable CGN AI System API independent of serving engine.
- vLLM is a candidate for supported GPU-backed serving. Start with one GPU if model fits; use tensor parallelism for multi-GPU single node; consider tensor plus pipeline parallelism across nodes only when benchmark justifies it.
- Benchmark throughput, latency, context, batching and KV cache under expected workload.
- Roll out through staging/canary/champion-challenger; preserve prior known-good version and rollback path.

References: https://huggingface.co/docs/transformers/ , https://huggingface.co/docs/peft/ , https://huggingface.co/docs/trl/ and https://docs.vllm.ai/
