-- ============================================================================
-- Degisiklik yapmadan once senkronizasyon ozeti
--
-- HEDEF projenin SQL Editor'unde, 01_setup_source_fdw.sql sonrasinda calistirin.
-- Hicbir INSERT veya UPDATE yapmaz.
-- ============================================================================

-- Ayni barkodun kaynakta veya hedefte birden fazla olmasi senkronizasyonu
-- belirsiz hale getirir. Bu iki sorgunun da satir dondurmemesi gerekir.
select 'kaynak' as konum, barcode, count(*) as adet
from inventory_sync_source.product_variants
group by barcode
having barcode is null or btrim(barcode) = '' or count(*) > 1

union all

select 'hedef' as konum, barcode, count(*) as adet
from public.product_variants
group by barcode
having barcode is null or btrim(barcode) = '' or count(*) > 1
order by konum, barcode;

-- Yapilacak islemlerin sayisal ozeti.
with source_inventory as (
  select
    p.id as source_product_id,
    p.created_at as source_created_at,
    p.purchase_price,
    p.sale_price,
    pv.barcode,
    pv.stock
  from inventory_sync_source.products p
  join inventory_sync_source.product_variants pv on pv.product_id = p.id
), comparison as (
  select
    src.*,
    target_variant.id as target_variant_id,
    target_product.purchase_price as target_purchase_price,
    target_product.sale_price as target_sale_price,
    target_variant.stock as target_stock
  from source_inventory src
  left join public.product_variants target_variant
    on target_variant.barcode = src.barcode
  left join public.products target_product
    on target_product.id = target_variant.product_id
)
select
  count(*) as kaynak_barkod_sayisi,
  count(*) filter (where target_variant_id is not null) as eslesen_barkod_sayisi,
  count(*) filter (
    where target_variant_id is not null
      and target_stock is distinct from stock
  ) as stogu_degisecek_barkod_sayisi,
  count(*) filter (
    where target_variant_id is not null
      and (
        target_purchase_price is distinct from purchase_price
        or target_sale_price is distinct from sale_price
      )
  ) as fiyati_degisecek_barkod_sayisi,
  count(*) filter (
    where target_variant_id is null
      and source_created_at >= current_timestamp - interval '5 minutes'
  ) as eklenecek_yeni_barkod_sayisi,
  count(distinct source_product_id) filter (
    where target_variant_id is null
      and source_created_at >= current_timestamp - interval '5 minutes'
  ) as yeni_veya_eksik_urun_sayisi
from comparison;

-- Son 5 dakikadaki urunlerden barkodu/varyanti olmayanlar barkodla tasinamaz.
select
  p.id,
  p.name,
  p.created_at
from inventory_sync_source.products p
where p.created_at >= current_timestamp - interval '5 minutes'
  and not exists (
    select 1
    from inventory_sync_source.product_variants pv
    where pv.product_id = p.id
  )
order by p.created_at desc;

-- Eklenecek yeni/eksik barkodlarin ayrintili on izlemesi.
select
  p.id as kaynak_urun_id,
  p.name,
  p.category,
  p.brand,
  p.purchase_price,
  p.sale_price,
  p.created_at,
  pv.size,
  pv.color,
  pv.stock,
  pv.barcode
from inventory_sync_source.products p
join inventory_sync_source.product_variants pv on pv.product_id = p.id
left join public.product_variants target_variant on target_variant.barcode = pv.barcode
where p.created_at >= current_timestamp - interval '5 minutes'
  and target_variant.id is null
order by p.created_at desc, p.id, pv.barcode;
