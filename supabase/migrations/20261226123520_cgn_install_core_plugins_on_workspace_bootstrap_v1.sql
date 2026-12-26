
create or replace function private.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_workspace_id uuid;
  v_display_name text;
begin
  v_display_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
    nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
    'CGN User'
  );

  insert into public.user_profiles (user_id, display_name, locale)
  values (new.id, v_display_name, 'th')
  on conflict (user_id) do nothing;

  insert into public.workspaces (name, workspace_type, owner_user_id)
  values (
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'workspace_name'), ''), 'Personal Workspace'),
    'personal',
    new.id
  )
  returning id into v_workspace_id;

  insert into public.workspace_members (workspace_id, user_id, role)
  values (v_workspace_id, new.id, 'owner');

  insert into public.plugin_installations(workspace_id,plugin_key,enabled,installed_by)
  select v_workspace_id,plugin_key,true,new.id
  from public.plugin_catalog
  where plugin_key in ('supabase-realtime','supabase-cron','cgn-runtime-worker','cgn-workflow-engine')
  on conflict (workspace_id,plugin_key) do nothing;

  return new;
end;
$function$;

revoke all on function private.handle_new_auth_user() from public,anon,authenticated;
