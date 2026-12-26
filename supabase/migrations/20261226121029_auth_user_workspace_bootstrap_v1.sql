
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

  return new;
end;
$function$;

revoke all on function private.handle_new_auth_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function private.handle_new_auth_user();
