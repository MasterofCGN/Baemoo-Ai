# CGN AI System — Repository Audit Baseline

Repository: https://github.com/MasterofCGN/Baemoo-Ai  
Baseline branch: main  
Baseline commit: ee0958de3a473698998fb3bc62bc45597b702616  
Audit method: GitHub metadata/tree and source-file review; not a full local build, dynamic security test or penetration test.

## 1. Current shape
- Product docs identify CGN AI System FullSystem v2.0 / application version 2.0.0.
- Backend: FastAPI, single-file app.py, SQLite, HTTPX and Fernet encryption.
- Frontend: static PWA under static/ with HTML/CSS/JavaScript.
- Provider adapters: OpenAI-compatible providers, Anthropic Messages API, Gemini generateContent API and custom compatible endpoint.
- Current navigation: AI Chat, API Connections, Credits & Usage, AI Agents and App Updates.
- Agents UI uses role prompt presets (Research Analyst, Software Architect, Content Creator, QA Reviewer); not autonomous tool-using orchestration.
- No PostgreSQL migrations, tenant model, RAG ingestion/indexing, durable orchestration service, model registry, training runner, evaluation harness, worker scheduler or audit policy service was identified in the reviewed project tree.
- Dockerfile and Docker Compose exist for current app.

## 2. Repository hygiene
The recursive Git tree contained 1,930 entries. Excluding .venv/Lib/site-packages/, 18 project files/directories remained in the reviewed tree. A Windows virtual environment and installed packages appear committed.
- Add .venv/, venv/, __pycache__/, bytecode, local DBs, .env, logs, generated datasets, checkpoints and staged update archives to .gitignore.
- Remove tracked virtual environment files in a separate reviewed cleanup commit.
- Keep dependencies in a lockfile or pinned requirements with hashes; do not commit installed binary packages as app source.

## 3. Security observations
- HTTP Basic middleware protects application routes only when BAEBOO_ADMIN_PASSWORD is set.
- If BAEBOO_MASTER_KEY is unset, code derives encryption from a fixed development fallback plus repository path.
- SQLite schema stores provider settings globally and conversations/messages without user or tenant ownership. Routes use numeric conversation IDs; owner checks were not observed in reviewed code.
- API key is not returned to the UI after save; keep secrets server-side in future refactor.
- README warns not to expose app directly to internet and clarifies usage is token count, not provider account balance.

## 4. Immediate engineering actions
1. Add environment validation and production startup guard.
2. Add security tests before refactoring routes.
3. Introduce identity and owner-scoped repository functions.
4. Add PostgreSQL schema/migration path without discarding SQLite chat history.
5. Split app.py into routers/services/data access/provider adapters.
6. Add CI tests, dependency audit and Docker build verification.
7. Retire committed .venv in a dedicated commit/PR with clear diff.

## 5. Not yet verified
- No local Windows execution test was run during repository-only inspection.
- No paid provider API call was made.
- No Supabase/Vercel project was created or changed.
- No public deployment was performed.
- No secrets, API keys or connector tokens were extracted or copied.
