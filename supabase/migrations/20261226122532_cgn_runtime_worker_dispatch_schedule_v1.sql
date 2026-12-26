
do $worker_cron$
begin
 if exists(select 1 from cron.job where jobname='cgn-runtime-worker-dispatch') then
  perform cron.unschedule(jobid) from cron.job where jobname='cgn-runtime-worker-dispatch';
 end if;
 perform cron.schedule(
  'cgn-runtime-worker-dispatch',
  '* * * * *',
  $job$
   select net.http_post(
    url := 'https://rvowqkyxcjxvkwecdpux.supabase.co/functions/v1/cgn-runtime-worker',
    headers := jsonb_build_object(
      'Content-Type','application/json',
      'x-cgn-worker-secret',(select decrypted_secret from vault.decrypted_secrets where name='cgn_runtime_worker_secret' limit 1)
    ),
    body := '{"limit":10}'::jsonb,
    timeout_milliseconds := 10000
   );
  $job$
 );
end;
$worker_cron$;
