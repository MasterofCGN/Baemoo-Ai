
create schema if not exists private;

create table public.user_profiles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 display_name text, avatar_url text, locale text not null default 'th' check(locale in ('th','en')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.workspaces (
 id uuid primary key default gen_random_uuid(), name text not null check(length(trim(name)) between 1 and 120),
 workspace_type text not null default 'personal' check(workspace_type in ('personal','team')),
 owner_user_id uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.workspace_members (
 workspace_id uuid not null references public.workspaces(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 role text not null default 'member' check(role in ('owner','admin','member','viewer')),
 invited_by uuid references auth.users(id) on delete set null, joined_at timestamptz not null default now(),
 primary key(workspace_id,user_id)
);
create table public.agents (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 name text not null, description text, system_prompt text, configuration jsonb not null default '{}'::jsonb,
 capability_grants jsonb not null default '[]'::jsonb, risk_level text not null default 'low' check(risk_level in ('low','medium','high','critical')),
 status text not null default 'draft' check(status in ('draft','active','paused','archived')),
 created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.model_registry (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 provider text not null, model_key text not null, display_name text not null,
 model_type text not null default 'chat' check(model_type in ('chat','embedding','image','audio','video','multimodal','rerank')),
 context_window integer check(context_window is null or context_window > 0),
 capabilities jsonb not null default '[]'::jsonb, pricing_metadata jsonb not null default '{}'::jsonb,
 is_enabled boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(workspace_id,provider,model_key)
);
create table public.provider_connections (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 provider text not null, label text not null, secret_ref text not null,
 status text not null default 'pending' check(status in ('pending','connected','error','disabled')),
 allowed_models jsonb not null default '[]'::jsonb, last_tested_at timestamptz,
 created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), unique(workspace_id,provider,label)
);
create table public.conversations (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, agent_id uuid references public.agents(id) on delete set null,
 title text, metadata jsonb not null default '{}'::jsonb, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.messages (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 conversation_id uuid not null references public.conversations(id) on delete cascade,
 sender_type text not null check(sender_type in ('system','user','assistant','agent','tool')),
 sender_user_id uuid references auth.users(id) on delete set null, content text not null,
 content_parts jsonb not null default '[]'::jsonb, model_provider text, model_key text,
 token_usage jsonb not null default '{}'::jsonb, retrieval_sources jsonb not null default '[]'::jsonb,
 created_at timestamptz not null default now()
);
create table public.knowledge_documents (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 title text not null, source_type text not null default 'upload', source_uri text, mime_type text, checksum_sha256 text,
 status text not null default 'queued' check(status in ('queued','processing','ready','failed','archived')),
 metadata jsonb not null default '{}'::jsonb, created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.knowledge_chunks (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 document_id uuid not null references public.knowledge_documents(id) on delete cascade,
 chunk_index integer not null check(chunk_index >= 0), content text not null,
 token_count integer check(token_count is null or token_count >= 0), metadata jsonb not null default '{}'::jsonb,
 created_at timestamptz not null default now(), unique(document_id,chunk_index)
);
create table public.memory_items (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, memory_type text not null default 'profile',
 content text not null, confidence numeric(4,3) check(confidence is null or confidence between 0 and 1),
 source text, expires_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.agent_runs (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 agent_id uuid references public.agents(id) on delete set null, conversation_id uuid references public.conversations(id) on delete set null,
 initiated_by uuid references auth.users(id) on delete set null,
 status text not null default 'queued' check(status in ('queued','running','succeeded','failed','cancelled','needs_approval')),
 input jsonb not null default '{}'::jsonb, output jsonb, error jsonb, usage jsonb not null default '{}'::jsonb,
 started_at timestamptz, finished_at timestamptz, created_at timestamptz not null default now()
);
create table public.approval_requests (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 run_id uuid references public.agent_runs(id) on delete cascade, requested_by uuid references auth.users(id) on delete set null,
 reviewed_by uuid references auth.users(id) on delete set null, action_type text not null, payload jsonb not null default '{}'::jsonb,
 status text not null default 'pending' check(status in ('pending','approved','rejected','expired','cancelled')),
 reason text, created_at timestamptz not null default now(), reviewed_at timestamptz
);
create table public.integrations (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 integration_key text not null, display_name text not null, secret_ref text, configuration jsonb not null default '{}'::jsonb,
 status text not null default 'disconnected' check(status in ('disconnected','connected','error','disabled')),
 created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), unique(workspace_id,integration_key)
);
create table public.usage_events (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.workspaces(id) on delete cascade,
 user_id uuid references auth.users(id) on delete set null, agent_run_id uuid references public.agent_runs(id) on delete set null,
 provider text, model_key text, input_tokens bigint not null default 0 check(input_tokens >= 0),
 output_tokens bigint not null default 0 check(output_tokens >= 0),
 estimated_cost numeric(18,8) not null default 0 check(estimated_cost >= 0),
 currency text not null default 'USD', metadata jsonb not null default '{}'::jsonb, created_at timestamptz not null default now()
);
create table public.audit_logs (
 id bigint generated always as identity primary key, workspace_id uuid not null references public.workspaces(id) on delete cascade,
 actor_user_id uuid references auth.users(id) on delete set null, action text not null,
 resource_type text, resource_id text, details jsonb not null default '{}'::jsonb, created_at timestamptz not null default now()
);

create index workspace_members_user_idx on public.workspace_members(user_id);
create index agents_workspace_status_idx on public.agents(workspace_id,status);
create index conversations_workspace_user_updated_idx on public.conversations(workspace_id,user_id,updated_at desc);
create index messages_conversation_created_idx on public.messages(conversation_id,created_at);
create index knowledge_documents_workspace_status_idx on public.knowledge_documents(workspace_id,status);
create index knowledge_chunks_document_idx on public.knowledge_chunks(document_id,chunk_index);
create index memory_items_user_workspace_idx on public.memory_items(user_id,workspace_id);
create index agent_runs_workspace_created_idx on public.agent_runs(workspace_id,created_at desc);
create index approval_requests_workspace_status_idx on public.approval_requests(workspace_id,status,created_at desc);
create index usage_events_workspace_created_idx on public.usage_events(workspace_id,created_at desc);
create index audit_logs_workspace_created_idx on public.audit_logs(workspace_id,created_at desc);

create or replace function private.has_workspace_role(p_workspace_id uuid, p_roles text[] default array['owner','admin','member','viewer'])
returns boolean language sql stable security definer set search_path = pg_catalog
as $$
 select exists (
  select 1 from public.workspace_members wm
  where wm.workspace_id = p_workspace_id
    and wm.user_id = (select auth.uid())
    and wm.role = any(p_roles)
 )
$$;
revoke all on function private.has_workspace_role(uuid,text[]) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.has_workspace_role(uuid,text[]) to authenticated;

alter table public.user_profiles enable row level security;
alter table public.workspaces enable row level security;
alter table public.workspace_members enable row level security;
alter table public.agents enable row level security;
alter table public.model_registry enable row level security;
alter table public.provider_connections enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.knowledge_documents enable row level security;
alter table public.knowledge_chunks enable row level security;
alter table public.memory_items enable row level security;
alter table public.agent_runs enable row level security;
alter table public.approval_requests enable row level security;
alter table public.integrations enable row level security;
alter table public.usage_events enable row level security;
alter table public.audit_logs enable row level security;

create policy profile_self on public.user_profiles for all to authenticated
using(user_id = (select auth.uid())) with check(user_id = (select auth.uid()));
create policy workspace_read on public.workspaces for select to authenticated
using(owner_user_id = (select auth.uid()) or private.has_workspace_role(id));
create policy workspace_create on public.workspaces for insert to authenticated
with check(owner_user_id = (select auth.uid()));
create policy workspace_admin_update on public.workspaces for update to authenticated
using(owner_user_id = (select auth.uid()) or private.has_workspace_role(id,array['owner','admin']))
with check(owner_user_id = (select auth.uid()) or private.has_workspace_role(id,array['owner','admin']));
create policy workspace_owner_delete on public.workspaces for delete to authenticated
using(owner_user_id = (select auth.uid()));

create policy member_read on public.workspace_members for select to authenticated
using(user_id = (select auth.uid()) or private.has_workspace_role(workspace_id,array['owner','admin']));
create policy member_insert on public.workspace_members for insert to authenticated
with check(
 (user_id = (select auth.uid()) and role = 'owner' and exists(select 1 from public.workspaces w where w.id = workspace_id and w.owner_user_id = (select auth.uid())))
 or private.has_workspace_role(workspace_id,array['owner','admin'])
);
create policy member_update on public.workspace_members for update to authenticated
using(private.has_workspace_role(workspace_id,array['owner','admin']))
with check(private.has_workspace_role(workspace_id,array['owner','admin']));
create policy member_delete on public.workspace_members for delete to authenticated
using(private.has_workspace_role(workspace_id,array['owner','admin']));

-- Standard workspace tables: members can read; owner/admin/member can write; viewer is read-only.
do $policies$
declare t text;
begin
 foreach t in array array['agents','model_registry','conversations','messages','knowledge_documents','knowledge_chunks','agent_runs','approval_requests','usage_events'] loop
  execute format('create policy %I on public.%I for select to authenticated using (private.has_workspace_role(workspace_id))', t||'_read', t);
  execute format('create policy %I on public.%I for all to authenticated using (private.has_workspace_role(workspace_id,array[''owner'',''admin'',''member''])) with check (private.has_workspace_role(workspace_id,array[''owner'',''admin'',''member'']))', t||'_write', t);
 end loop;
end
$policies$;

create policy provider_connections_admin on public.provider_connections for all to authenticated
using(private.has_workspace_role(workspace_id,array['owner','admin']))
with check(private.has_workspace_role(workspace_id,array['owner','admin']));
create policy integrations_admin on public.integrations for all to authenticated
using(private.has_workspace_role(workspace_id,array['owner','admin']))
with check(private.has_workspace_role(workspace_id,array['owner','admin']));
create policy memory_self on public.memory_items for all to authenticated
using(user_id = (select auth.uid()) and private.has_workspace_role(workspace_id,array['owner','admin','member']))
with check(user_id = (select auth.uid()) and private.has_workspace_role(workspace_id,array['owner','admin','member']));
create policy audit_admin_read on public.audit_logs for select to authenticated
using(private.has_workspace_role(workspace_id,array['owner','admin']));
create policy audit_actor_insert on public.audit_logs for insert to authenticated
with check(actor_user_id = (select auth.uid()) and private.has_workspace_role(workspace_id,array['owner','admin','member']));

grant select,insert,update on public.user_profiles to authenticated;
grant select,insert,update,delete on public.workspaces,public.workspace_members,public.agents,public.model_registry,public.provider_connections,public.conversations,public.messages,public.knowledge_documents,public.knowledge_chunks,public.memory_items,public.agent_runs,public.approval_requests,public.integrations to authenticated;
grant select,insert on public.usage_events,public.audit_logs to authenticated;
