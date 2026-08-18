-- AURABUTIK Supabase SQL Editor'unde calistirin.

-- Manuel test: sonuc JSON'unda status = ok olmali.
select inventory_sync.sync_balkan_to_aurabutik();

-- Job tanimi.
select jobid, jobname, schedule, command, active
from cron.job
where jobname = 'balkan-to-aurabutik-inventory-5min';

-- Son 20 calisma. status genellikle succeeded olmali.
select
  runid,
  jobid,
  status,
  return_message,
  start_time,
  end_time
from cron.job_run_details
where jobid in (
  select jobid
  from cron.job
  where jobname = 'balkan-to-aurabutik-inventory-5min'
)
order by runid desc
limit 20;
