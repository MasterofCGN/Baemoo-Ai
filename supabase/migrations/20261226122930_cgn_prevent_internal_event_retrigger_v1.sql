
create or replace function private.enqueue_event_workflows()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare wf record; v_job_id uuid;
begin
 if new.source in ('automation','cgn-runtime-worker') then return new; end if;
 for wf in
  select id,workspace_id,name,definition from public.automation_workflows
  where workspace_id=new.workspace_id and is_enabled=true and trigger_type='event' and event_type=new.event_type
 loop
  insert into public.runtime_jobs(workspace_id,job_type,payload,status,priority,max_attempts,dedupe_key)
  values(wf.workspace_id,'automation',jsonb_build_object('workflow_id',wf.id,'workflow_name',wf.name,
   'trigger_type','event','event_id',new.id,'event_type',new.event_type,'event_payload',new.payload,
   'steps',coalesce(wf.definition->'steps','[]'::jsonb)),'queued',0,3,wf.id::text||':event:'||new.id::text)
  on conflict(workspace_id,dedupe_key) do nothing returning id into v_job_id;
  if v_job_id is not null then
   insert into public.automation_runs(workspace_id,workflow_id,job_id,trigger_type,status,input)
   values(wf.workspace_id,wf.id,v_job_id,'event','queued',jsonb_build_object('event_id',new.id,'event_type',new.event_type,'payload',new.payload));
  end if;
  v_job_id:=null;
 end loop;
 return new;
end;
$function$;
