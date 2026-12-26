
drop policy if exists automation_runs_insert_manual_members on public.automation_runs;
create policy automation_runs_insert_manual_members on public.automation_runs
for insert to authenticated
with check (
 private.has_workspace_role(workspace_id,array['owner','admin','member'])
 and status='queued'
 and trigger_type='manual'
 and exists (
  select 1 from public.runtime_jobs j
  where j.id=job_id and j.workspace_id=automation_runs.workspace_id
    and j.job_type='automation' and j.status='queued'
 )
);
grant insert on public.automation_runs to authenticated;

create or replace function public.cgn_enqueue_workflow(p_workflow_id uuid,p_input jsonb default '{}'::jsonb)
returns uuid
language plpgsql
security invoker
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
revoke all on function public.cgn_enqueue_workflow(uuid,jsonb) from public,anon;
grant execute on function public.cgn_enqueue_workflow(uuid,jsonb) to authenticated;
