# CGN Automation, Runtime and Realtime

## Live architecture

- **Scheduler:** Supabase `pg_cron` checks enabled interval workflows every minute.
- **Durable job queue:** `public.runtime_jobs` stores queued/running/succeeded/failed/dead-letter jobs.
- **Worker:** Supabase Edge Function `cgn-runtime-worker` claims jobs using `FOR UPDATE SKIP LOCKED`, records heartbeats, executes supported actions, and completes/retries jobs.
- **Realtime:** `runtime_jobs`, `automation_runs`, `runtime_events`, and `runtime_workers` are members of the `supabase_realtime` publication.
- **Event triggers:** inserts into `runtime_events` enqueue matching event workflows. Internal automation/worker events are excluded to prevent recursive loops.
- **Plugin catalog:** workspace-installable native modules are seeded in `plugin_catalog`.

## Supported workflow actions in worker v1

- `health_check`
- `noop`
- `emit_event`

The worker rejects unknown actions and records an error. LLM/provider execution, outbound webhooks, arbitrary shell/code execution, and external side effects are intentionally not enabled until their credential and approval contracts are implemented.

## Security

- Workspace rows use `private.has_workspace_role` RLS policies.
- Plugin installation requires Owner/Admin.
- Runtime queue mutations and worker RPCs are restricted to `service_role`.
- The worker uses a random dispatch token stored in Supabase Vault; the token is not stored in Git or browser code.
- Edge Function JWT gateway verification is disabled only because the function validates the Vault-backed worker token itself using constant-time comparison.
- No service-role key or worker token is exposed to the browser.

## Operational schedules

- `cgn-ai-automation-tick`: every minute, enqueue due scheduled workflows.
- `cgn-runtime-worker-dispatch`: every minute, call the Edge worker.
- `cgn-runtime-stale-recovery`: every minute, requeue expired worker leases or dead-letter exhausted jobs.

## Setup

1. Sign up/sign in from the Automation, Plugin Hub, or Runtime page using Supabase Auth.
2. The Auth trigger creates a profile and Personal Workspace.
3. Install the native modules in Plugin Hub.
4. Create a manual, interval-scheduled, or event-triggered workflow.
5. Use Run now for a manual execution and inspect the live job/event stream.

The current browser client uses only the Supabase publishable key and authenticated user session. Row-level access is enforced by Postgres RLS.
