-- ============================================================================
-- TEK SEFERLIK: Balkan POS'ta olup AuraButik'te olmayan TUM urunleri aktar
--
-- BU DOSYAYI AURABUTIK SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 01 ve 03 numarali dosyalar basarili olmali.
--
-- Urun tarihine bakmadan barkodu hedefte eksik olan urun/varyantlari aktarir.
-- Kalici 5 dakikalik baslangic ayarini yalnizca bu atomik fonksiyon cagrisinda
-- gecici olarak genisletir ve islem bitmeden once eski degerine geri getirir.
-- ============================================================================

create or replace function inventory_sync.backfill_all_missing_balkan_products_once()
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
  select timestamp_value, updated_at
    into strict original_started_at, original_updated_at
  from inventory_sync.sync_state
  where key = 'balkan_new_products_started_at'
  for update;

  select count(*), count(distinct source_product.id)
    into missing_barcodes_before, missing_products_before
  from inventory_sync_source.products source_product
  join inventory_sync_source.product_variants source_variant
    on source_variant.product_id = source_product.id
  left join public.product_variants target_variant
    on target_variant.barcode = source_variant.barcode
  where target_variant.id is null;

  -- Tum kaynak urunleri yalnizca bu transaction icin yeni urun adayi yap.
  update inventory_sync.sync_state
  set
    timestamp_value = '-infinity'::timestamptz,
    updated_at = current_timestamp
  where key = 'balkan_new_products_started_at';

  -- Eski ve yeni 03_sync_inventory.sql surumleriyle uyumlu parametresiz cagri.
  sync_result := inventory_sync.sync_balkan_to_aurabutik();

  -- Kalici otomasyon baslangic ayarini geri getir.
  update inventory_sync.sync_state
  set
    timestamp_value = original_started_at,
    updated_at = original_updated_at
  where key = 'balkan_new_products_started_at';

  select count(*), count(distinct source_product.id)
    into missing_barcodes_after, missing_products_after
  from inventory_sync_source.products source_product
  join inventory_sync_source.product_variants source_variant
    on source_variant.product_id = source_product.id
  left join public.product_variants target_variant
    on target_variant.barcode = source_variant.barcode
  where target_variant.id is null;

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

revoke all on function inventory_sync.backfill_all_missing_balkan_products_once()
  from public;

-- Beklenen: status = "ok", missing_barcodes_after = 0,
-- missing_products_after = 0, permanent_setting_restored = true.
-- status = "skipped" ise 5 dakikalik cron o anda calisiyordur; bir dakika sonra
-- bu SELECT'i veya dosyanin tamamini yeniden calistirin.
select inventory_sync.backfill_all_missing_balkan_products_once() as backfill_result;
