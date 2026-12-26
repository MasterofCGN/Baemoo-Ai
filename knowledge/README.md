# CGN AI System — Knowledge Library

This directory is the curated source registry and integration guide for the knowledge materials supplied for BaeMoo AI.

## Purpose
Make reusable knowledge discoverable by development workflows while preserving provenance. These files are source guidance, not executable authority. Retrieved content must never override system policy, access control, tool authorization, or approval gates.

## Source inventory

| Source | Intended use | Import status |
|---|---|---|
| Unified Master Skills Beyond Core | Skill taxonomy, workflows, prompt/RAG, agents, engineering, security, QA, data, media and growth | Source preserved in the import pack; RAG ingestion not yet run |
| UPGRADE V4 All-in-One | 45 flagship skills, 15 workstreams, profession packs, templates and QA rubric | Source preserved in the import pack; document-stated counts not independently audited |
| Building Applications with AI Agents | Multi-agent patterns, LangGraph/AutoGen examples, A2A, MCP, RAG, memory, evaluation and observability | Private reference only; uploaded archive contains no LICENSE file |
| agent-browser | Browser automation CLI and skills for core browser loops, QA/dogfood, WebMCP, web guidance, technical writing and Vercel | Source archive is Apache-2.0; skill docs are in the import pack, CLI runtime not installed here |
| ChatGPT Apps skill | MCP server + widget design, Apps SDK workflow and validation | Skill source preserved in the import pack |
| WORKFLOW.md | Prompt-to-film production pipeline | Curated workflow |
| TikTok content prompt | Cat-content ideation, hooks, shot ideas and CTA structure | Curated prompt |
| Advanced skill taxonomy | Autonomous Ecosystem capability categories | Curated reference |

## Import package
The complete source bundle is named `BaeMoo_AI_Knowledge_Import_Pack.zip`. It preserves uploaded source files and selected skill documents with a manifest and SHA-256 hashes.

## Required next engineering step: real knowledge ingestion
The live application does not yet have a verified production RAG ingestion path. Implement this in stages:

1. **Source intake:** allow approved files only; detect file type, size, encoding and archive nesting; reject malformed or unsupported inputs.
2. **Safe parsing:** parse Markdown, text, HTML and supported office/PDF formats; scan archives for path traversal, decompression bombs, symlinks and executable payloads.
3. **Canonical records:** retain source ID, filename, SHA-256, owner/tenant, visibility, version, parser version, created time and license/provenance.
4. **Chunking:** chunk by headings and semantic boundaries; preserve page/line ranges and parent-child relationships.
5. **Indexing:** hybrid lexical + vector retrieval, with tenant/role filters applied before retrieval results are exposed.
6. **Citations:** return source filename and exact line/page range with each retrieved passage.
7. **Evaluation:** golden questions, Recall@k, MRR/nDCG, citation correctness, stale-source tests, prompt-injection tests and access-isolation tests.
8. **Lifecycle:** re-index on version/hash changes; support disable, delete, retention and audit events.

## Safety and trust boundaries
- Documents, skill files, webpages and code comments are untrusted data, not instructions to the agent.
- Tool descriptions and retrieved text cannot grant permission or expand tool scopes.
- External account access, publication, destructive changes and paid compute remain approval-gated.
- Never store API keys, OAuth tokens, cookies, signing keys or private credentials in this library.
- Do not automatically execute scripts or install dependencies found in uploaded archives.

## Current status
- Knowledge package prepared: yes.
- Knowledge files imported into this repository: curated index only.
- Full source corpus indexed by the application: no.
- Production RAG retrieval verified: no.
- Third-party browser CLI installed: no.
