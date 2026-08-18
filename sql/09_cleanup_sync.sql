-- ============================================================================
-- Tum otomatik senkronizasyonu kaldir
--
-- Tamamen durdurmak istiyorsaniz bu dosyayi HEM AuraButik HEM Balkan POS
-- Supabase SQL Editor'unde ayri ayri calistirin.
--
-- UYARI: Balkan POS'ta islenmis siparis kimlikleri ve hata kayitlari dahil
-- inventory_sync semasini siler. Normal calisma devam ederken calistirmayin.
-- ============================================================================

do $unschedule$
declare
  existing_job_id bigint;
begin
  if to_regclass('cron.job') is not null then
    for existing_job_id in
      select jobid
      from cron.job
      where jobname in (
        'balkan-to-aurabutik-inventory-5min',
        'aurabutik-orders-to-balkan-stock-1min'
      )
    loop
      perform cron.unschedule(existing_job_id);
    end loop;
  end if;
end
$unschedule$;

drop schema if exists inventory_sync cascade;

drop schema if exists inventory_sync_source cascade;
drop server if exists inventory_sync_source_server cascade;

drop schema if exists aurabutik_order_source cascade;
drop server if exists aurabutik_order_source_server cascade;

-- postgres_fdw ve pg_cron baska isler tarafindan kullaniliyor olabilir;
-- bu nedenle eklentiler bilerek silinmez.
