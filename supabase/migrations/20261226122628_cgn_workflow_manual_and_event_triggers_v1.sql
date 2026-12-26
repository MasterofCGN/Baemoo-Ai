
create or replace function public.cgn_enqueue_workflow(p_workflow_id uuid,p_input jsonb default '{}'::jsonb)
returns uuid
language plpgsql
security definer
set search_path=''
as $function$
declare v_workflow public.automation_workflows; v_job_id uuid; v_run_id uuid; v_uid uuid;
begin
 v_uid:=auth.uid();
 if v_uid is null then raise exception 'authentication_required'; end if;
 select * into v_workflow from public.automation_workflows where id=p_workflow_id for update;
 if not found then raise exception 'workflow_not_found'; end if;
 if not private.has_workspace_role(v_workflow.workspace_id,array['owner','admin','member']) then
  raise exception 'workspace_access_denied';
 end if;
 if not v_workflow.is_enabled then raise exception 'workflow_disabled'; end if;
 insert into public.runtime_jobs(workspace_id,job_type,payload,status,priority,max_attempts,created_by)
 values(v_workflow.workspace_id,'automation',
  jsonb_build_object('workflow_id',v_workflow.id,'workflow_name',v_workflow.name,
   'trigger_type','manual','steps',coalesce(v_workflow.definition->'steps','[]'::jsonb),'input',coalesce(p_input,'{}'::jsonb)),
  'queued',0,3,v_uid)
 returning id into v_job_id;
 insert into public.automation_runs(workspace_id,workflow_id,job_id,trigger_type,status,input)
 values(v_workflow.workspace_id,v_workflow.id,v_job_id,'manual','queued',coalesce(p_input,'{}'::jsonb))
 returning id into v_run_id;
 return v_job_id;
end;
$function$;

create or replace function private.enqueue_event_workflows()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare wf record; v_job_id uuid;
begin
 for wf in
  select id,workspace_id,name,definition
  from public.automation_workflows
  where workspace_id=new.workspace_id and is_enabled=true
    and trigger_type='event' and event_type=new.event_type
 loop
  insert into public.runtime_jobs(workspace_id,job_type,payload,status,priority,max_attempts,dedupe_key)
  values(wf.workspace_id,'automation',
   jsonb_build_object('workflow_id',wf.id,'workflow_name',wf.name,'trigger_type','event',
    'event_id',new.id,'event_type',new.event_type,'event_payload',new.payload,
    'steps',coalesce(wf.definition->'steps','[]'::jsonb)),
   'queued',0,3,wf.id::text||':event:'||new.id::text)
  on conflict(workspace_id,dedupe_key) do nothing returning id into v_job_id;
  if v_job_id is not null then
   insert into public.automation_runs(workspace_id,workflow_id,job_id,trigger_type,status,input)
   values(wf.workspace_id,wf.id,v_job_id,'event','queued',
    jsonb_build_object('event_id',new.id,'event_type',new.event_type,'payload',new.payload));
  end if;
  v_job_id:=null;
 end loop;
 return new;
end;
$function$;

drop trigger if exists runtime_event_enqueue_workflows on public.runtime_events;
create trigger runtime_event_enqueue_workflows
after insert on public.runtime_events
for each row execute function private.enqueue_event_workflows();

revoke all on function public.cgn_enqueue_workflow(uuid,jsonb) from public,anon;
grant execute on function public.cgn_enqueue_workflow(uuid,jsonb) to authenticated;
revoke all on function private.enqueue_event_workflows() from public,anon,authenticated;
