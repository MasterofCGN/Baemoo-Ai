# Supabase database migrations

All files in this folder are read-back copies of applied migrations from live project rvowqkyxcjxvkwecdpux (CGN-AI-System, ap-northeast-1), not speculative SQL.

Applied migration history:
- 20261226115346 secure_rls_auto_enable_function
- 20261226115543 cgn_ai_core_foundation_v1
- 20261226115621 cgn_ai_core_security_integrity_v1
- 20261226121029 auth_user_workspace_bootstrap_v1
- 20261226121225 revoke_anon_default_table_grants_v1
- 20261226122427 cgn_automation_runtime_realtime_v1
- 20261226122532 cgn_runtime_worker_dispatch_schedule_v1
- 20261226122628 cgn_workflow_manual_and_event_triggers_v1
- 20261226122930 cgn_prevent_internal_event_retrigger_v1
- 20261226122954 cgn_runtime_stale_job_recovery_v1
- 20261226123218 cgn_enqueue_workflow_invoker_security_v1
- 20261226123520 cgn_install_core_plugins_on_workspace_bootstrap_v1

Do not replay these versions against the already-migrated remote database. Create a new timestamped migration for future changes and verify it before applying.

The separate root migrations/0001_platform_core.sql creates the legacy baeboo schema for the standalone PostgreSQL CI fixture. It is not the live public-schema migration history.
