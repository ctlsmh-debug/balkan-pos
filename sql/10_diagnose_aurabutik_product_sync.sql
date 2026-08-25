-- ============================================================================
-- AuraButik urun senkronizasyonu tek-cagri tani raporu
--
-- BU DOSYAYI AURABUTIK SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- Veri degistirmez ve senkronizasyonu tetiklemez. Cron, FDW, baslangic zamani,
-- mukerrer barkodlar ve AuraButik'te eksik kaynak urunleri JSON olarak raporlar.
-- ============================================================================

create or replace function inventory_sync.diagnose_balkan_to_aurabutik()
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public, inventory_sync, inventory_sync_source, cron
as $diagnose$
declare
  report jsonb := '{}'::jsonb;
  job_definition jsonb := '[]'::jsonb;
  recent_runs jsonb := '[]'::jsonb;
  source_error jsonb := null;
  state_error jsonb := null;
  source_ok boolean := false;
  state_ok boolean := false;
  sync_started_at timestamptz;
  source_product_count bigint := 0;
  source_variant_count bigint := 0;
  latest_source_product_at timestamptz;
  missing_since_state_count bigint := 0;
  missing_any_age_count bigint := 0;
  source_duplicate_barcode_count bigint := 0;
  target_duplicate_barcode_count bigint := 0;
  missing_sample jsonb := '[]'::jsonb;
begin
  report := jsonb_build_object(
    'checked_at', current_timestamp,
    'database', current_database(),
    'sync_function_exists',
      to_regprocedure('inventory_sync.sync_balkan_to_aurabutik()') is not null,
    'source_foreign_products_exists',
      to_regclass('inventory_sync_source.products') is not null,
    'source_foreign_variants_exists',
      to_regclass('inventory_sync_source.product_variants') is not null
  );

  -- Cron tanimi ve son calismalar. pg_cron yoksa rapor hata yerine aciklama verir.
  begin
    select coalesce(jsonb_agg(to_jsonb(job_row)), '[]'::jsonb)
      into job_definition
    from (
      select jobid, jobname, schedule, command, active, database, username
      from cron.job
      where jobname = 'balkan-to-aurabutik-inventory-5min'
      order by jobid desc
    ) job_row;

    select coalesce(jsonb_agg(to_jsonb(run_row)), '[]'::jsonb)
      into recent_runs
    from (
      select
        runid,
        jobid,
        status,
        return_message,
        start_time,
        end_time,
        end_time - start_time as duration
      from cron.job_run_details
      where jobid in (
        select jobid
        from cron.job
        where jobname = 'balkan-to-aurabutik-inventory-5min'
      )
      order by runid desc
      limit 20
    ) run_row;
  exception
    when others then
      job_definition := jsonb_build_array(jsonb_build_object(
        'diagnostic_error_code', sqlstate,
        'diagnostic_error', sqlerrm
      ));
  end;

  report := report || jsonb_build_object(
    'cron_job', job_definition,
    'recent_cron_runs', recent_runs
  );

  -- Yeni urunlerin hangi tarihten itibaren kapsama alindigini bul.
  begin
    select timestamp_value
      into strict sync_started_at
    from inventory_sync.sync_state
    where key = 'balkan_new_products_started_at';

    state_ok := true;
  exception
    when others then
      state_error := jsonb_build_object('code', sqlstate, 'message', sqlerrm);
  end;

  report := report || jsonb_build_object(
    'sync_state_ok', state_ok,
    'new_products_started_at', sync_started_at,
    'sync_state_error', state_error
  );

  -- FDW baglantisini gercek sorguyla test et. Sifre degistirildiyse burada
  -- password authentication failed benzeri bir hata gorunur.
  begin
    select count(*), max(created_at)
      into source_product_count, latest_source_product_at
    from inventory_sync_source.products;

    select count(*)
      into source_variant_count
    from inventory_sync_source.product_variants;

    source_ok := true;
  exception
    when others then
      source_error := jsonb_build_object('code', sqlstate, 'message', sqlerrm);
  end;

  report := report || jsonb_build_object(
    'source_connection_ok', source_ok,
    'source_connection_error', source_error,
    'source_product_count', source_product_count,
    'source_variant_count', source_variant_count,
    'latest_source_product_at', latest_source_product_at
  );

  if source_ok then
    select count(*)
      into source_duplicate_barcode_count
    from (
      select source_variant.barcode
      from inventory_sync_source.product_variants source_variant
      group by source_variant.barcode
      having source_variant.barcode is null
         or btrim(source_variant.barcode) = ''
         or count(*) > 1
    ) duplicate_source;

    select count(*)
      into target_duplicate_barcode_count
    from (
      select target_variant.barcode
      from public.product_variants target_variant
      group by target_variant.barcode
      having target_variant.barcode is null
         or btrim(target_variant.barcode) = ''
         or count(*) > 1
    ) duplicate_target;

    select count(*)
      into missing_any_age_count
    from inventory_sync_source.products source_product
    join inventory_sync_source.product_variants source_variant
      on source_variant.product_id = source_product.id
    left join public.product_variants target_variant
      on target_variant.barcode = source_variant.barcode
    where target_variant.id is null;

    if state_ok then
      select count(*)
        into missing_since_state_count
      from inventory_sync_source.products source_product
      join inventory_sync_source.product_variants source_variant
        on source_variant.product_id = source_product.id
      left join public.product_variants target_variant
        on target_variant.barcode = source_variant.barcode
      where source_product.created_at >= sync_started_at
        and target_variant.id is null;
    end if;

    select coalesce(jsonb_agg(to_jsonb(missing_row)), '[]'::jsonb)
      into missing_sample
    from (
      select
        source_product.id as source_product_id,
        source_product.name,
        source_product.created_at,
        source_variant.barcode,
        source_variant.size,
        source_variant.color,
        source_variant.stock,
        case
          when state_ok then source_product.created_at >= sync_started_at
          else null
        end as eligible_by_sync_state
      from inventory_sync_source.products source_product
      join inventory_sync_source.product_variants source_variant
        on source_variant.product_id = source_product.id
      left join public.product_variants target_variant
        on target_variant.barcode = source_variant.barcode
      where target_variant.id is null
      order by source_product.created_at desc nulls last, source_product.id
      limit 100
    ) missing_row;
  end if;

  report := report || jsonb_build_object(
    'source_duplicate_or_empty_barcodes', source_duplicate_barcode_count,
    'target_duplicate_or_empty_barcodes', target_duplicate_barcode_count,
    'missing_barcodes_since_sync_start', missing_since_state_count,
    'missing_barcodes_any_age', missing_any_age_count,
    'missing_sample_max_100', missing_sample,
    'interpretation', jsonb_build_object(
      'cron_job_empty', '04_schedule_inventory_sync_5min.sql kurulu degil veya job silinmis',
      'cron_failed', 'recent_cron_runs icindeki return_message alanini kontrol edin',
      'source_connection_false', 'FDW host/kullanici/sifre veya ag baglantisi hatali',
      'duplicate_count_positive', 'Senkronizasyon guvenlik kontrolu nedeniyle durur',
      'missing_since_start_positive', 'Manuel sync cagrisi hata vermeli veya urun esleme kontrolune takilmali',
      'missing_any_only_positive', 'Urun kalici baslangic tarihinden eski; tek seferlik backfill gerekir'
    )
  );

  return report;
end
$diagnose$;

revoke all on function inventory_sync.diagnose_balkan_to_aurabutik() from public;

select jsonb_pretty(inventory_sync.diagnose_balkan_to_aurabutik()) as diagnostic_report;
