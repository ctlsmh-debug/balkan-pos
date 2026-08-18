-- ============================================================================
-- AuraButik siparislerini Balkan POS stoklarina 1 dakikada bir uygula
--
-- BU DOSYAYI BALKAN POS SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 05 ve 06 numarali SQL dosyalari basarili olmali.
-- ============================================================================

create extension if not exists pg_cron;

do $unschedule$
declare
  existing_job_id bigint;
begin
  for existing_job_id in
    select jobid
    from cron.job
    where jobname = 'aurabutik-orders-to-balkan-stock-1min'
  loop
    perform cron.unschedule(existing_job_id);
  end loop;
end
$unschedule$;

select cron.schedule(
  'aurabutik-orders-to-balkan-stock-1min',
  '* * * * *',
  $job$select inventory_sync.pull_aurabutik_orders_to_balkan();$job$
) as scheduled_job_id;

select jobid, jobname, schedule, command, active
from cron.job
where jobname = 'aurabutik-orders-to-balkan-stock-1min';
