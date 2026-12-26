# Supabase database migrations

This directory records the live public-schema migration history for CGN AI System. Files were read back from `supabase_migrations.schema_migrations` in project `rvowqkyxcjxvkwecdpux` and committed verbatim.

- `20261226115346_secure_rls_auto_enable_function.sql`
- `20261226115543_cgn_ai_core_foundation_v1.sql`
- `20261226115621_cgn_ai_core_security_integrity_v1.sql`
- `20261226121029_auth_user_workspace_bootstrap_v1.sql`
- `20261226121225_revoke_anon_default_table_grants_v1.sql`

Target: CGN-AI-System, region `ap-northeast-1`.

Do not replay existing versions against the already-migrated remote database. Create a new timestamped migration for future changes and verify it before applying.

The separate root `migrations/0001_platform_core.sql` creates the legacy `baeboo` schema for the standalone PostgreSQL CI fixture. It is not the live public-schema migration history.
