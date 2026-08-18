-- ============================================================================
-- AuraButik'te Balkan POS -> AuraButik envanter isini 5 dakikada bir calistir
--
-- BU DOSYAYI AURABUTIK SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 01 ve 03 numarali SQL dosyalari basarili olmali.
-- ============================================================================

create extension if not exists pg_cron;

-- Dosya tekrar calistirilirsa ayni isimde ikinci bir job olusturma.
do $unschedule$
declare
  existing_job_id bigint;
begin
  for existing_job_id in
    select jobid
    from cron.job
    where jobname = 'balkan-to-aurabutik-inventory-5min'
  loop
    perform cron.unschedule(existing_job_id);
  end loop;
end
$unschedule$;

select cron.schedule(
  'balkan-to-aurabutik-inventory-5min',
  '*/5 * * * *',
  $job$select inventory_sync.sync_balkan_to_aurabutik();$job$
) as scheduled_job_id;

select jobid, jobname, schedule, command, active
from cron.job
where jobname = 'balkan-to-aurabutik-inventory-5min';
