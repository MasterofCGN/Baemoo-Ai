# Supabase database migrations

This directory records the live public-schema migration history for CGN AI System.

The first three files were read back verbatim from `supabase_migrations.schema_migrations` in project `rvowqkyxcjxvkwecdpux` on 2026-12-26:

- `20261226115346_secure_rls_auto_enable_function.sql`
- `20261226115543_cgn_ai_core_foundation_v1.sql`
- `20261226115621_cgn_ai_core_security_integrity_v1.sql`

The Auth bootstrap migration was applied and verified on 2026-12-26:

- `20261226121029_auth_user_workspace_bootstrap_v1.sql`

Target: CGN-AI-System, region `ap-northeast-1`.

Do not replay existing versions against the already-migrated remote database. Create a new timestamped migration for future changes and verify it before applying.

The separate root `migrations/0001_platform_core.sql` creates the legacy `baeboo` schema for the standalone PostgreSQL CI fixture. It is not the live public-schema migration history.
