-- ============================================================================
-- TEK SEFERLIK: Balkan POS'taki son 3 gunluk eksik urunleri AuraButik'e aktar
--
-- BU DOSYAYI AURABUTIK SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 01 ve 03 numarali dosyalar basarili olmali.
--
-- Eski ve yeni 03_sync_inventory.sql surumleriyle uyumludur. Kalici 5 dakikalik
-- baslangic ayarini transaction icinde gecici olarak 3 gun yapar, senkronizasyonu
-- calistirir ve ayni transaction bitmeden once eski ayari geri yukler.
-- Hata olursa transaction rollback ile ayar ve veri degisiklikleri geri alinir.
-- ============================================================================

begin;

-- Mevcut kalici ayari eksiksiz sakla.
create temp table inventory_sync_backfill_state_backup on commit drop as
select key, timestamp_value, updated_at
from inventory_sync.sync_state
where key = 'balkan_new_products_started_at';

-- 03 kurulumu eksikse anlasilir bir hata ver.
do $validate_state$
begin
  if not exists (
    select 1 from inventory_sync_backfill_state_backup
  ) then
    raise exception 'balkan_new_products_started_at ayari bulunamadi. Once 03_sync_inventory.sql calistirilmali.';
  end if;
end
$validate_state$;

-- Aktarimdan once eksik urun/varyant ozeti.
select
  count(*) as aktarim_oncesi_eksik_barkod,
  count(distinct p.id) as aktarim_oncesi_eksik_urun
from inventory_sync_source.products p
join inventory_sync_source.product_variants source_variant
  on source_variant.product_id = p.id
left join public.product_variants target_variant
  on target_variant.barcode = source_variant.barcode
where p.created_at >= current_timestamp - interval '3 days'
  and target_variant.id is null;

-- Yalnizca bu transaction icinde yeni urun kapsamını 3 gune genislet.
update inventory_sync.sync_state
set
  timestamp_value = current_timestamp - interval '3 days',
  updated_at = current_timestamp
where key = 'balkan_new_products_started_at';

-- Parametresiz fonksiyon eski/yeni 03 surumlerinin ikisinde de bulunur.
-- Sonuc status degeri "ok" olmali. "skipped" gorulurse baska cron calismasi
-- devam ediyordur; bu dosyayi biraz sonra yeniden calistirin.
select inventory_sync.sync_balkan_to_aurabutik() as backfill_result;

-- Basarili aktarimdan sonra iki deger de 0 olmali.
select
  count(*) as aktarim_sonrasi_eksik_barkod,
  count(distinct p.id) as aktarim_sonrasi_eksik_urun
from inventory_sync_source.products p
join inventory_sync_source.product_variants source_variant
  on source_variant.product_id = p.id
left join public.product_variants target_variant
  on target_variant.barcode = source_variant.barcode
where p.created_at >= current_timestamp - interval '3 days'
  and target_variant.id is null;

-- Kalici 5 dakikalik (veya kullanicinin onceki) baslangic ayarini geri getir.
update inventory_sync.sync_state current_state
set
  timestamp_value = backup.timestamp_value,
  updated_at = backup.updated_at
from inventory_sync_backfill_state_backup backup
where current_state.key = backup.key;

commit;
