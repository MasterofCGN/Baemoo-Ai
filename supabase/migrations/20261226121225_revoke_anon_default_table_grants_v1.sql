
revoke all privileges on table
  public.user_profiles,
  public.workspaces,
  public.workspace_members,
  public.agents,
  public.model_registry,
  public.provider_connections,
  public.conversations,
  public.messages,
  public.knowledge_documents,
  public.knowledge_chunks,
  public.memory_items,
  public.agent_runs,
  public.approval_requests,
  public.integrations,
  public.usage_events,
  public.audit_logs
from anon, authenticated;

grant select, insert, update on table public.user_profiles to authenticated;
grant select, insert, update, delete on table
  public.workspaces,
  public.workspace_members,
  public.agents,
  public.model_registry,
  public.provider_connections,
  public.conversations,
  public.knowledge_documents,
  public.knowledge_chunks,
  public.memory_items,
  public.integrations
to authenticated;
grant select, insert on table public.messages, public.agent_runs, public.usage_events, public.audit_logs to authenticated;
grant select, insert, update on table public.approval_requests to authenticated;
