
create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

create table if not exists public.plugin_catalog (
  plugin_key text primary key, display_name text not null, category text not null,
  description text not null default '', version text not null default '1.0.0',
  runtime text not null default 'native', capabilities jsonb not null default '[]'::jsonb,
  config_schema jsonb not null default '{}'::jsonb, is_available boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.plugin_installations (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  plugin_key text not null references public.plugin_catalog(plugin_key),
  enabled boolean not null default true, configuration jsonb not null default '{}'::jsonb,
  installed_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique(workspace_id, plugin_key)
);
create table if not exists public.automation_workflows (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 120),
  description text not null default '',
  trigger_type text not null default 'manual' check (trigger_type in ('manual','schedule','event')),
  schedule_interval_seconds integer, next_run_at timestamptz, event_type text,
  definition jsonb not null default '{"steps":[]}'::jsonb,
  is_enabled boolean not null default false, last_triggered_at timestamptz,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check ((trigger_type='schedule' and schedule_interval_seconds between 60 and 2678400 and next_run_at is not null)
    or (trigger_type<>'schedule' and schedule_interval_seconds is null)),
  check (trigger_type<>'event' or nullif(trim(event_type),'') is not null)
);
create table if not exists public.runtime_jobs (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  job_type text not null, payload jsonb not null default '{}'::jsonb,
  status text not null default 'queued' check (status in ('queued','running','succeeded','failed','dead_letter')),
  priority smallint not null default 0, attempts integer not null default 0 check (attempts>=0),
  max_attempts integer not null default 3 check (max_attempts between 1 and 20),
  available_at timestamptz not null default now(), locked_by text, locked_at timestamptz,
  result jsonb, error jsonb, dedupe_key text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), started_at timestamptz, finished_at timestamptz,
  updated_at timestamptz not null default now(), unique(workspace_id,dedupe_key)
);
create table if not exists public.automation_runs (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  workflow_id uuid not null references public.automation_workflows(id) on delete cascade,
  job_id uuid unique references public.runtime_jobs(id) on delete set null,
  trigger_type text not null check (trigger_type in ('manual','schedule','event')),
  status text not null default 'queued' check (status in ('queued','running','succeeded','failed','cancelled')),
  input jsonb not null default '{}'::jsonb, output jsonb, error jsonb,
  started_at timestamptz, finished_at timestamptz, created_at timestamptz not null default now()
);
create table if not exists public.runtime_events (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  event_type text not null, source text not null default 'system',
  payload jsonb not null default '{}'::jsonb, correlation_id uuid,
  created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now()
);
create table if not exists public.runtime_workers (
  worker_id text not null, workspace_id uuid not null references public.workspaces(id) on delete cascade,
  worker_name text not null, status text not null default 'online'
    check (status in ('online','idle','offline','degraded')),
  last_heartbeat timestamptz not null default now(), metadata jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(), primary key(worker_id,workspace_id)
);

create index if not exists automation_workflows_due_idx on public.automation_workflows(next_run_at)
  where is_enabled=true and trigger_type='schedule';
create index if not exists runtime_jobs_claim_idx on public.runtime_jobs(priority desc,available_at,created_at)
  where status='queued';
create index if not exists runtime_jobs_workspace_created_idx on public.runtime_jobs(workspace_id,created_at desc);
create index if not exists automation_runs_workspace_created_idx on public.automation_runs(workspace_id,created_at desc);
create index if not exists runtime_events_workspace_created_idx on public.runtime_events(workspace_id,created_at desc);

alter table public.plugin_catalog enable row level security;
alter table public.plugin_installations enable row level security;
alter table public.automation_workflows enable row level security;
alter table public.runtime_jobs enable row level security;
alter table public.automation_runs enable row level security;
alter table public.runtime_events enable row level security;
alter table public.runtime_workers enable row level security;

drop policy if exists plugin_catalog_read_authenticated on public.plugin_catalog;
create policy plugin_catalog_read_authenticated on public.plugin_catalog for select to authenticated using (true);
drop policy if exists plugin_installations_read_members on public.plugin_installations;
create policy plugin_installations_read_members on public.plugin_installations for select to authenticated using (private.has_workspace_role(workspace_id));
drop policy if exists plugin_installations_insert_admins on public.plugin_installations;
create policy plugin_installations_insert_admins on public.plugin_installations for insert to authenticated with check (private.has_workspace_role(workspace_id,array['owner','admin']));
drop policy if exists plugin_installations_update_admins on public.plugin_installations;
create policy plugin_installations_update_admins on public.plugin_installations for update to authenticated using (private.has_workspace_role(workspace_id,array['owner','admin'])) with check (private.has_workspace_role(workspace_id,array['owner','admin']));
drop policy if exists plugin_installations_delete_admins on public.plugin_installations;
create policy plugin_installations_delete_admins on public.plugin_installations for delete to authenticated using (private.has_workspace_role(workspace_id,array['owner','admin']));

drop policy if exists automation_workflows_read_members on public.automation_workflows;
create policy automation_workflows_read_members on public.automation_workflows for select to authenticated using (private.has_workspace_role(workspace_id));
drop policy if exists automation_workflows_insert_members on public.automation_workflows;
create policy automation_workflows_insert_members on public.automation_workflows for insert to authenticated with check (private.has_workspace_role(workspace_id,array['owner','admin','member']));
drop policy if exists automation_workflows_update_members on public.automation_workflows;
create policy automation_workflows_update_members on public.automation_workflows for update to authenticated using (private.has_workspace_role(workspace_id,array['owner','admin','member'])) with check (private.has_workspace_role(workspace_id,array['owner','admin','member']));
drop policy if exists automation_workflows_delete_admins on public.automation_workflows;
create policy automation_workflows_delete_admins on public.automation_workflows for delete to authenticated using (private.has_workspace_role(workspace_id,array['owner','admin']));

drop policy if exists runtime_jobs_read_members on public.runtime_jobs;
create policy runtime_jobs_read_members on public.runtime_jobs for select to authenticated using (private.has_workspace_role(workspace_id));
drop policy if exists runtime_jobs_insert_members on public.runtime_jobs;
create policy runtime_jobs_insert_members on public.runtime_jobs for insert to authenticated with check (private.has_workspace_role(workspace_id,array['owner','admin','member']));
drop policy if exists automation_runs_read_members on public.automation_runs;
create policy automation_runs_read_members on public.automation_runs for select to authenticated using (private.has_workspace_role(workspace_id));
drop policy if exists runtime_events_read_members on public.runtime_events;
create policy runtime_events_read_members on public.runtime_events for select to authenticated using (private.has_workspace_role(workspace_id));
drop policy if exists runtime_workers_read_members on public.runtime_workers;
create policy runtime_workers_read_members on public.runtime_workers for select to authenticated using (private.has_workspace_role(workspace_id));

revoke all on public.plugin_catalog,public.plugin_installations,public.automation_workflows,public.runtime_jobs,
 public.automation_runs,public.runtime_events,public.runtime_workers from anon,authenticated;
grant select on public.plugin_catalog to authenticated;
grant select,insert,update,delete on public.plugin_installations,public.automation_workflows to authenticated;
grant select,insert on public.runtime_jobs to authenticated;
grant select on public.automation_runs,public.runtime_events,public.runtime_workers to authenticated;
grant all on public.plugin_catalog,public.plugin_installations,public.automation_workflows,public.runtime_jobs,
 public.automation_runs,public.runtime_events,public.runtime_workers to service_role;

insert into public.plugin_catalog(plugin_key,display_name,category,description,version,runtime,capabilities)
values
 ('supabase-realtime','Supabase Realtime','realtime','Live database changes, presence and event channels.','1.0.0','supabase','["postgres_changes","broadcast","presence"]'::jsonb),
 ('supabase-cron','Supabase Scheduler','automation','Schedules due workflows and enqueues durable runtime jobs.','1.0.0','postgres','["interval_schedule","scheduled_enqueue"]'::jsonb),
 ('cgn-runtime-worker','CGN Runtime Worker','runtime','Claims, executes, retries and records runtime jobs.','1.0.0','edge_function','["job_claim","retry","heartbeat","event_log"]'::jsonb),
 ('cgn-workflow-engine','CGN Workflow Engine','automation','Workspace-scoped manual, scheduled and event-triggered workflows.','1.0.0','postgres+edge_function','["manual_trigger","interval_trigger","event_trigger","run_history"]'::jsonb),
 ('cgn-webhook-gateway','CGN Webhook Gateway','integration','Authenticated inbound webhook entrypoint for approved integrations.','1.0.0','edge_function','["webhook_ingress","signature_validation"]'::jsonb)
on conflict (plugin_key) do update set display_name=excluded.display_name,category=excluded.category,
 description=excluded.description,version=excluded.version,runtime=excluded.runtime,
 capabilities=excluded.capabilities,is_available=true;

create or replace function private.enqueue_due_automation_jobs()
returns integer language plpgsql security definer set search_path=''
as $function$
declare wf record; v_job_id uuid; v_count integer:=0; v_due_at timestamptz; v_steps jsonb;
begin
 for wf in
  select id,workspace_id,name,schedule_interval_seconds,next_run_at,definition
  from public.automation_workflows
  where is_enabled=true and trigger_type='schedule' and next_run_at<=now()
  order by next_run_at for update skip locked limit 100
 loop
  v_due_at:=wf.next_run_at;
  v_steps:=coalesce(wf.definition->'steps','[]'::jsonb);
  insert into public.runtime_jobs(workspace_id,job_type,payload,status,priority,max_attempts,dedupe_key)
  values(wf.workspace_id,'automation',jsonb_build_object('workflow_id',wf.id,'workflow_name',wf.name,
    'trigger_type','schedule','steps',v_steps),'queued',0,3,
    wf.id::text||':'||floor(extract(epoch from v_due_at))::bigint::text)
  on conflict(workspace_id,dedupe_key) do nothing returning id into v_job_id;
  if v_job_id is not null then
   insert into public.automation_runs(workspace_id,workflow_id,job_id,trigger_type,status,input)
   values(wf.workspace_id,wf.id,v_job_id,'schedule','queued',jsonb_build_object('scheduled_for',v_due_at));
   v_count:=v_count+1;
  end if;
  update public.automation_workflows
  set next_run_at=v_due_at+(greatest(1,floor(extract(epoch from(now()-v_due_at))/schedule_interval_seconds)::integer+1)
    *schedule_interval_seconds)*interval '1 second',
    last_triggered_at=now(),updated_at=now()
  where id=wf.id;
  v_job_id:=null;
 end loop;
 return v_count;
end;
$function$;

create or replace function public.cgn_claim_runtime_jobs(p_limit integer default 10,p_worker_id text default 'cgn-edge-worker')
returns setof public.runtime_jobs language sql security definer set search_path=''
as $function$
 with picked as (
  select j.id from public.runtime_jobs j
  where j.status='queued' and j.available_at<=now()
  order by j.priority desc,j.available_at,j.created_at
  for update skip locked limit greatest(1,least(coalesce(p_limit,10),50))
 )
 update public.runtime_jobs j set status='running',attempts=j.attempts+1,locked_by=p_worker_id,
  locked_at=now(),started_at=coalesce(j.started_at,now()),updated_at=now()
 from picked where j.id=picked.id returning j.*;
$function$;

create or replace function public.cgn_complete_runtime_job(p_job_id uuid,p_worker_id text,p_status text,
 p_result jsonb default null,p_error jsonb default null)
returns boolean language plpgsql security definer set search_path=''
as $function$
declare v_job public.runtime_jobs; v_final_status text;
begin
 if p_status not in ('succeeded','failed') then raise exception 'Invalid completion status'; end if;
 select * into v_job from public.runtime_jobs where id=p_job_id and status='running' and locked_by=p_worker_id for update;
 if not found then return false; end if;
 v_final_status:=case when p_status='failed' and v_job.attempts<v_job.max_attempts then 'queued'
  when p_status='failed' then 'dead_letter' else 'succeeded' end;
 update public.runtime_jobs set status=v_final_status,
  result=case when p_status='succeeded' then p_result else result end,
  error=case when p_status='failed' then p_error else null end,
  available_at=case when v_final_status='queued' then now()+(least(v_job.attempts*30,3600)*interval '1 second') else available_at end,
  locked_by=null,locked_at=null,
  finished_at=case when v_final_status in ('succeeded','dead_letter') then now() else null end,updated_at=now()
 where id=p_job_id;
 update public.automation_runs set
  status=case when v_final_status='queued' then 'queued' when v_final_status='succeeded' then 'succeeded' else 'failed' end,
  output=case when p_status='succeeded' then p_result else output end,
  error=case when p_status='failed' then p_error else null end,
  finished_at=case when v_final_status in ('succeeded','dead_letter') then now() else null end
 where job_id=p_job_id;
 insert into public.runtime_events(workspace_id,event_type,source,payload,correlation_id)
 values(v_job.workspace_id,'runtime.job.'||v_final_status,'cgn-runtime-worker',
  jsonb_build_object('job_id',p_job_id,'job_type',v_job.job_type,'attempt',v_job.attempts,'error',p_error),p_job_id);
 return true;
end;
$function$;

create or replace function public.cgn_runtime_worker_secret()
returns text language sql security definer set search_path=''
as $function$
 select decrypted_secret from vault.decrypted_secrets where name='cgn_runtime_worker_secret' limit 1;
$function$;

create or replace function public.cgn_runtime_worker_heartbeat(p_workspace_id uuid,p_worker_id text,
 p_worker_name text,p_status text,p_metadata jsonb default '{}'::jsonb)
returns void language sql security definer set search_path=''
as $function$
 insert into public.runtime_workers(worker_id,workspace_id,worker_name,status,last_heartbeat,metadata,updated_at)
 values(p_worker_id,p_workspace_id,p_worker_name,p_status,now(),coalesce(p_metadata,'{}'::jsonb),now())
 on conflict(worker_id,workspace_id) do update set worker_name=excluded.worker_name,status=excluded.status,
 last_heartbeat=now(),metadata=excluded.metadata,updated_at=now();
$function$;

revoke all on function private.enqueue_due_automation_jobs() from public,anon,authenticated;
revoke all on function public.cgn_claim_runtime_jobs(integer,text) from public,anon,authenticated;
revoke all on function public.cgn_complete_runtime_job(uuid,text,text,jsonb,jsonb) from public,anon,authenticated;
revoke all on function public.cgn_runtime_worker_secret() from public,anon,authenticated;
revoke all on function public.cgn_runtime_worker_heartbeat(uuid,text,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.cgn_claim_runtime_jobs(integer,text) to service_role;
grant execute on function public.cgn_complete_runtime_job(uuid,text,text,jsonb,jsonb) to service_role;
grant execute on function public.cgn_runtime_worker_secret() to service_role;
grant execute on function public.cgn_runtime_worker_heartbeat(uuid,text,text,text,jsonb) to service_role;

select vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'cgn_runtime_worker_secret',
 'Private auth token for CGN Runtime Edge worker and pg_cron dispatcher')
where not exists(select 1 from vault.decrypted_secrets where name='cgn_runtime_worker_secret');

do $realtime$
declare tbl text;
begin
 foreach tbl in array array['runtime_jobs','automation_runs','runtime_events','runtime_workers'] loop
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=tbl) then
   execute format('alter publication supabase_realtime add table public.%I',tbl);
  end if;
 end loop;
end;
$realtime$;

do $cron$
begin
 if exists(select 1 from cron.job where jobname='cgn-ai-automation-tick') then
  perform cron.unschedule(jobid) from cron.job where jobname='cgn-ai-automation-tick';
 end if;
 perform cron.schedule('cgn-ai-automation-tick','* * * * *','select private.enqueue_due_automation_jobs();');
end;
$cron$;
