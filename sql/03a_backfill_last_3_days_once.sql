-- ============================================================================
-- TEK SEFERLIK: Balkan POS'taki son 3 gunluk eksik urunleri AuraButik'e aktar
--
-- BU DOSYAYI AURABUTIK SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 01 ve 03 numarali dosyalar basarili olmali.
--
-- Kalici 5 dakikalik cron ayarini degistirmez. Yalnizca bu cagri icin
-- current_timestamp - interval '3 days' baslangicini kullanir.
-- ============================================================================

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

-- Tek seferlik 3 gunluk backfill. Sonuc status degeri "ok" olmali.
select inventory_sync.sync_balkan_to_aurabutik(
  current_timestamp - interval '3 days'
) as backfill_result;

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
