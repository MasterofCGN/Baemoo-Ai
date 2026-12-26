create or replace function public.cgn_provider_secret_upsert(
  p_workspace_id uuid,
  p_user_id uuid,
  p_provider text,
  p_secret text,
  p_model text
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public, vault
as $$
declare
  v_role text;
  v_connection_id uuid;
  v_old_secret_id uuid;
  v_secret_id uuid;
begin
  if p_provider not in ('openai','anthropic','gemini','deepseek','openrouter') then
    raise exception 'unsupported_provider' using errcode = '22023';
  end if;
  if p_secret is null or length(p_secret) < 16 or length(p_secret) > 8192 then
    raise exception 'invalid_provider_secret' using errcode = '22023';
  end if;
  if p_model is null or length(trim(p_model)) < 1 or length(p_model) > 200
     or p_model ~ '[[:cntrl:]]' then
    raise exception 'invalid_model' using errcode = '22023';
  end if;

  select wm.role into v_role
  from public.workspace_members wm
  where wm.workspace_id = p_workspace_id and wm.user_id = p_user_id;

  if v_role is null or v_role not in ('owner','admin') then
    raise exception 'workspace_admin_required' using errcode = '42501';
  end if;

  select pc.id, nullif(pc.secret_ref, '')::uuid
    into v_connection_id, v_old_secret_id
  from public.provider_connections pc
  where pc.workspace_id = p_workspace_id
    and pc.provider = p_provider
    and pc.label = 'primary'
  for update;

  v_secret_id := vault.create_secret(
    p_secret,
    'cgn-provider-' || p_workspace_id::text || '-' || p_provider || '-' || gen_random_uuid()::text,
    'Encrypted provider API credential for CGN AI System workspace'
  );

  if v_connection_id is null then
    insert into public.provider_connections(
      workspace_id, provider, label, secret_ref, status, allowed_models, created_by
    ) values (
      p_workspace_id, p_provider, 'primary', v_secret_id::text, 'connected',
      jsonb_build_array(trim(p_model)), p_user_id
    ) returning id into v_connection_id;
  else
    update public.provider_connections
      set secret_ref = v_secret_id::text,
          status = 'connected',
          allowed_models = jsonb_build_array(trim(p_model)),
          created_by = p_user_id,
          updated_at = now(),
          last_tested_at = null
    where id = v_connection_id;
  end if;

  if v_old_secret_id is not null and v_old_secret_id <> v_secret_id then
    delete from vault.secrets where id = v_old_secret_id;
  end if;

  return jsonb_build_object('id', v_connection_id, 'provider', p_provider, 'model', trim(p_model), 'status', 'connected');
end;
$$;

create or replace function public.cgn_provider_secret_read(
  p_workspace_id uuid, p_user_id uuid, p_provider text
)
returns text
language plpgsql
security definer
set search_path = pg_catalog, public, vault
as $$
declare
  v_role text;
  v_secret text;
begin
  if p_provider not in ('openai','anthropic','gemini','deepseek','openrouter') then
    raise exception 'unsupported_provider' using errcode = '22023';
  end if;
  select wm.role into v_role from public.workspace_members wm
  where wm.workspace_id = p_workspace_id and wm.user_id = p_user_id;
  if v_role is null or v_role not in ('owner','admin','member') then
    raise exception 'workspace_membership_required' using errcode = '42501';
  end if;
  select ds.decrypted_secret into v_secret
  from public.provider_connections pc
  join vault.decrypted_secrets ds on ds.id = pc.secret_ref::uuid
  where pc.workspace_id = p_workspace_id and pc.provider = p_provider
    and pc.label = 'primary' and pc.status = 'connected'
  limit 1;
  return v_secret;
end;
$$;

create or replace function public.cgn_provider_secret_delete(
  p_workspace_id uuid, p_user_id uuid, p_provider text
)
returns boolean
language plpgsql
security definer
set search_path = pg_catalog, public, vault
as $$
declare
  v_role text;
  v_secret_id uuid;
begin
  if p_provider not in ('openai','anthropic','gemini','deepseek','openrouter') then
    raise exception 'unsupported_provider' using errcode = '22023';
  end if;
  select wm.role into v_role from public.workspace_members wm
  where wm.workspace_id = p_workspace_id and wm.user_id = p_user_id;
  if v_role is null or v_role not in ('owner','admin') then
    raise exception 'workspace_admin_required' using errcode = '42501';
  end if;
  select nullif(pc.secret_ref, '')::uuid into v_secret_id
  from public.provider_connections pc
  where pc.workspace_id = p_workspace_id and pc.provider = p_provider and pc.label = 'primary'
  for update;
  delete from public.provider_connections
  where workspace_id = p_workspace_id and provider = p_provider and label = 'primary';
  if v_secret_id is not null then delete from vault.secrets where id = v_secret_id; end if;
  return true;
end;
$$;

revoke all on function public.cgn_provider_secret_upsert(uuid,uuid,text,text,text) from public, anon, authenticated;
revoke all on function public.cgn_provider_secret_read(uuid,uuid,text) from public, anon, authenticated;
revoke all on function public.cgn_provider_secret_delete(uuid,uuid,text) from public, anon, authenticated;
grant execute on function public.cgn_provider_secret_upsert(uuid,uuid,text,text,text) to service_role;
grant execute on function public.cgn_provider_secret_read(uuid,uuid,text) to service_role;
grant execute on function public.cgn_provider_secret_delete(uuid,uuid,text) to service_role;
