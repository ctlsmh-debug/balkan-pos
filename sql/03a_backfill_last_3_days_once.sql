-- ============================================================================
-- TEK SEFERLIK: Balkan POS'taki son 3 gunluk eksik urunleri AuraButik'e aktar
--
-- BU DOSYAYI AURABUTIK SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 01 ve 03 numarali dosyalar basarili olmali.
--
-- Eski ve yeni 03_sync_inventory.sql surumleriyle uyumludur.
-- Supabase SQL Editor her komutu ayri transaction'da calistirsa bile sorun
-- olmamasi icin TEMP TABLE kullanmaz; butun backfill tek fonksiyon cagrisinda
-- atomik olarak tamamlanir.
-- ============================================================================

create or replace function inventory_sync.backfill_balkan_products_last_3_days_once()
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public, inventory_sync, inventory_sync_source
as $backfill$
declare
  original_started_at timestamptz;
  original_updated_at timestamptz;
  sync_result jsonb;
  missing_barcodes_before bigint;
  missing_products_before bigint;
  missing_barcodes_after bigint;
  missing_products_after bigint;
begin
  -- Kalici 5 dakikalik ayari degiskenlerde sakla.
  select timestamp_value, updated_at
    into strict original_started_at, original_updated_at
  from inventory_sync.sync_state
  where key = 'balkan_new_products_started_at'
  for update;

  select count(*), count(distinct p.id)
    into missing_barcodes_before, missing_products_before
  from inventory_sync_source.products p
  join inventory_sync_source.product_variants source_variant
    on source_variant.product_id = p.id
  left join public.product_variants target_variant
    on target_variant.barcode = source_variant.barcode
  where p.created_at >= current_timestamp - interval '3 days'
    and target_variant.id is null;

  -- Yalnizca bu fonksiyon cagrisinin transaction'i icinde kapsami 3 gune cikar.
  -- Diger oturumlar commit edilmemis bu gecici degeri goremez.
  update inventory_sync.sync_state
  set
    timestamp_value = current_timestamp - interval '3 days',
    updated_at = current_timestamp
  where key = 'balkan_new_products_started_at';

  -- Parametresiz fonksiyon eski/yeni 03 surumlerinin ikisinde de bulunur.
  sync_result := inventory_sync.sync_balkan_to_aurabutik();

  -- Kalici 5 dakikalik (veya onceki ozel) ayari geri getir.
  update inventory_sync.sync_state
  set
    timestamp_value = original_started_at,
    updated_at = original_updated_at
  where key = 'balkan_new_products_started_at';

  select count(*), count(distinct p.id)
    into missing_barcodes_after, missing_products_after
  from inventory_sync_source.products p
  join inventory_sync_source.product_variants source_variant
    on source_variant.product_id = p.id
  left join public.product_variants target_variant
    on target_variant.barcode = source_variant.barcode
  where p.created_at >= current_timestamp - interval '3 days'
    and target_variant.id is null;

  return jsonb_build_object(
    'status', sync_result ->> 'status',
    'sync_result', sync_result,
    'missing_barcodes_before', missing_barcodes_before,
    'missing_products_before', missing_products_before,
    'missing_barcodes_after', missing_barcodes_after,
    'missing_products_after', missing_products_after,
    'permanent_setting_restored', true
  );
exception
  when no_data_found then
    raise exception 'balkan_new_products_started_at ayari bulunamadi. Once 03_sync_inventory.sql calistirilmali.';
end
$backfill$;

revoke all on function inventory_sync.backfill_balkan_products_last_3_days_once()
  from public;

-- Tek seferlik aktarimi calistir. Beklenen:
-- status = "ok", missing_barcodes_after = 0, missing_products_after = 0.
-- status = "skipped" ise baska cron calisiyordur; bir dakika sonra bu SELECT'i
-- veya dosyanin tamamini tekrar calistirin.
select inventory_sync.backfill_balkan_products_last_3_days_once() as backfill_result;
