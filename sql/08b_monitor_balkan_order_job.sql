-- BALKAN POS Supabase SQL Editor'unde calistirin.

-- Manuel test: sonuc JSON'unda status = ok olmali.
select inventory_sync.pull_aurabutik_orders_to_balkan();

-- Islenemeyen siparis satirlari (normal durumda bos olmali).
select *
from inventory_sync.aurabutik_order_sync_errors
order by last_seen_at desc;

-- Son islenen 20 AuraButik siparis satiri.
select *
from inventory_sync.processed_aurabutik_sale_items
order by processed_at desc
limit 20;

-- Job tanimi.
select jobid, jobname, schedule, command, active
from cron.job
where jobname = 'aurabutik-orders-to-balkan-stock-1min';

-- Son 20 cron calismasi.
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
  where jobname = 'aurabutik-orders-to-balkan-stock-1min'
)
order by runid desc
limit 20;
