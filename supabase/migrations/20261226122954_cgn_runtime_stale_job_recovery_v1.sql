
create or replace function private.recover_stale_runtime_jobs()
returns integer language plpgsql security definer set search_path=''
as $function$
declare v_count integer;
begin
 with stale as (
  select id,workspace_id,attempts,max_attempts
  from public.runtime_jobs
  where status='running' and locked_at < now()-interval '5 minutes'
  for update skip locked
 ), recovered as (
  update public.runtime_jobs j
  set status=case when s.attempts>=s.max_attempts then 'dead_letter' else 'queued' end,
      available_at=now(),locked_by=null,locked_at=null,
      error=jsonb_build_object('code','worker_lease_expired','message','Worker did not complete within lease window'),
      finished_at=case when s.attempts>=s.max_attempts then now() else null end,
      updated_at=now()
  from stale s where j.id=s.id
  returning j.id,j.status
 )
 update public.automation_runs ar
 set status=case when r.status='queued' then 'queued' else 'failed' end,
     error=jsonb_build_object('code','worker_lease_expired'),
     finished_at=case when r.status='dead_letter' then now() else null end
 from recovered r where ar.job_id=r.id;
 get diagnostics v_count = row_count;
 return v_count;
end;
$function$;
revoke all on function private.recover_stale_runtime_jobs() from public,anon,authenticated;
do $cron$
begin
 if exists(select 1 from cron.job where jobname='cgn-runtime-stale-recovery') then
  perform cron.unschedule(jobid) from cron.job where jobname='cgn-runtime-stale-recovery';
 end if;
 perform cron.schedule('cgn-runtime-stale-recovery','* * * * *','select private.recover_stale_runtime_jobs();');
end;
$cron$;
