
-- Tighten workspace policies: SELECT is separated from write policies to avoid duplicate permissive SELECT rules.
do $fix$
declare t text;
begin
 foreach t in array array['agents','model_registry','conversations','messages','knowledge_documents','knowledge_chunks','agent_runs','approval_requests','usage_events'] loop
  execute format('drop policy if exists %I on public.%I', t||'_read', t);
  execute format('drop policy if exists %I on public.%I', t||'_write', t);
 end loop;
end
$fix$;

-- Common read/write policies for editable workspace resources.
do $fix$
declare t text;
begin
 foreach t in array array['agents','model_registry','conversations','knowledge_documents','knowledge_chunks'] loop
  execute format('create policy %I on public.%I for select to authenticated using (private.has_workspace_role(workspace_id))', t||'_select_members', t);
  execute format('create policy %I on public.%I for insert to authenticated with check (private.has_workspace_role(workspace_id,array[''owner'',''admin'',''member'']))', t||'_insert_members', t);
  execute format('create policy %I on public.%I for update to authenticated using (private.has_workspace_role(workspace_id,array[''owner'',''admin'',''member''])) with check (private.has_workspace_role(workspace_id,array[''owner'',''admin'',''member'']))', t||'_update_members', t);
  execute format('create policy %I on public.%I for delete to authenticated using (private.has_workspace_role(workspace_id,array[''owner'',''admin'']))', t||'_delete_admins', t);
 end loop;
end
$fix$;

-- Messages are append-only for client users; server-side service_role can maintain them.
create policy messages_select_members on public.messages for select to authenticated
using(private.has_workspace_role(workspace_id));
create policy messages_insert_members on public.messages for insert to authenticated
with check(private.has_workspace_role(workspace_id,array['owner','admin','member']) and (sender_type <> 'user' or sender_user_id = (select auth.uid())));

-- Agent runs are created by members and updated by trusted backend workers.
create policy agent_runs_select_members on public.agent_runs for select to authenticated
using(private.has_workspace_role(workspace_id));
create policy agent_runs_insert_members on public.agent_runs for insert to authenticated
with check(private.has_workspace_role(workspace_id,array['owner','admin','member']) and (initiated_by is null or initiated_by = (select auth.uid())));

-- Approval requests: requester creates; workspace admins review.
create policy approval_requests_select_members on public.approval_requests for select to authenticated
using(private.has_workspace_role(workspace_id));
create policy approval_requests_insert_self on public.approval_requests for insert to authenticated
with check(requested_by = (select auth.uid()) and private.has_workspace_role(workspace_id,array['owner','admin','member']));
create policy approval_requests_update_admins on public.approval_requests for update to authenticated
using(private.has_workspace_role(workspace_id,array['owner','admin']))
with check(private.has_workspace_role(workspace_id,array['owner','admin']));

-- Usage events are readable by members and client inserts must be attributed to the caller.
create policy usage_events_select_members on public.usage_events for select to authenticated
using(private.has_workspace_role(workspace_id));
create policy usage_events_insert_self on public.usage_events for insert to authenticated
with check(user_id = (select auth.uid()) and private.has_workspace_role(workspace_id,array['owner','admin','member']));

-- Enforce same-workspace parent/child relationships.
alter table public.agents add constraint agents_id_workspace_unique unique(id,workspace_id);
alter table public.conversations add constraint conversations_id_workspace_unique unique(id,workspace_id);
alter table public.knowledge_documents add constraint knowledge_documents_id_workspace_unique unique(id,workspace_id);
alter table public.agent_runs add constraint agent_runs_id_workspace_unique unique(id,workspace_id);

alter table public.conversations drop constraint conversations_agent_id_fkey;
alter table public.conversations add constraint conversations_agent_workspace_fkey
 foreign key(agent_id,workspace_id) references public.agents(id,workspace_id);
alter table public.messages drop constraint messages_conversation_id_fkey;
alter table public.messages add constraint messages_conversation_workspace_fkey
 foreign key(conversation_id,workspace_id) references public.conversations(id,workspace_id) on delete cascade;
alter table public.knowledge_chunks drop constraint knowledge_chunks_document_id_fkey;
alter table public.knowledge_chunks add constraint knowledge_chunks_document_workspace_fkey
 foreign key(document_id,workspace_id) references public.knowledge_documents(id,workspace_id) on delete cascade;
alter table public.agent_runs drop constraint agent_runs_agent_id_fkey;
alter table public.agent_runs add constraint agent_runs_agent_workspace_fkey
 foreign key(agent_id,workspace_id) references public.agents(id,workspace_id);
alter table public.agent_runs drop constraint agent_runs_conversation_id_fkey;
alter table public.agent_runs add constraint agent_runs_conversation_workspace_fkey
 foreign key(conversation_id,workspace_id) references public.conversations(id,workspace_id);

-- Supporting indexes for foreign-key joins and common workspace filters.
create index if not exists conversations_agent_id_idx on public.conversations(agent_id);
create index if not exists conversations_user_id_idx on public.conversations(user_id);
create index if not exists messages_workspace_id_idx on public.messages(workspace_id);
create index if not exists messages_sender_user_id_idx on public.messages(sender_user_id);
create index if not exists agent_runs_agent_id_idx on public.agent_runs(agent_id);
create index if not exists agent_runs_conversation_id_idx on public.agent_runs(conversation_id);
create index if not exists agent_runs_initiated_by_idx on public.agent_runs(initiated_by);
create index if not exists approval_requests_run_id_idx on public.approval_requests(run_id);
create index if not exists approval_requests_requested_by_idx on public.approval_requests(requested_by);
create index if not exists approval_requests_reviewed_by_idx on public.approval_requests(reviewed_by);
create index if not exists usage_events_user_id_idx on public.usage_events(user_id);
create index if not exists usage_events_agent_run_id_idx on public.usage_events(agent_run_id);
create index if not exists audit_logs_actor_user_id_idx on public.audit_logs(actor_user_id);
create index if not exists knowledge_chunks_workspace_id_idx on public.knowledge_chunks(workspace_id);
create index if not exists memory_items_workspace_id_idx on public.memory_items(workspace_id);
create index if not exists workspace_members_invited_by_idx on public.workspace_members(invited_by);
