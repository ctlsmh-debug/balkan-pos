-- ============================================================================
-- Barkoda gore stok/fiyat senkronizasyonu ve son 15 gunluk yeni urun aktarimi
--
-- HEDEF projenin SQL Editor'unde calistirin.
-- Varsayilan yon: Balkan POS (kaynak/FDW) -> AuraButik (hedef/public).
--
-- Davranis:
--   1. Hedefte barkodu bulunan TUM kaynak varyantlarin stock degerini kaynaktaki
--      mutlak degere esitler (stok eklemez).
--   2. Eslesen barkodun urununde purchase_price ve sale_price degerlerini
--      kaynaga esitler.
--   3. Yalnizca son 15 gunde olusturulan kaynak urunlerin hedefte eksik
--      barkodlarini ekler. Urun hedefte hic yoksa once products satirini ekler.
--   4. Hedeften kayit silmez.
--   5. Islem atomiktir: kontrolde veya aktarimda hata olursa her sey geri alinir.
--
-- Bu dosya tekrar calistirilabilir (idempotent).
-- ============================================================================

begin;

set local lock_timeout = '10s';
set local statement_timeout = '5min';

-- Senkronizasyon devam ederken hedef envantere eszamanli yazilmasini engeller.
lock table public.products in share row exclusive mode;
lock table public.product_variants in share row exclusive mode;

-- Uzak veriyi bir kez okuyup ayni anlik goruntu uzerinden islem yap.
create temp table inventory_sync_data on commit drop as
select
  p.id as source_product_id,
  p.name,
  p.category,
  p.brand,
  p.source,
  p.purchase_price,
  p.sale_price,
  p.created_at as source_created_at,
  pv.size,
  pv.color,
  pv.stock,
  pv.barcode,
  (p.created_at >= current_timestamp - interval '15 days') as is_recent
from inventory_sync_source.products p
join inventory_sync_source.product_variants pv on pv.product_id = p.id;

-- Barkod ve urun eslemelerindeki belirsizliklerde yanlis kaydi guncellemek
-- yerine islemi guvenli bicimde durdur.
do $validation$
begin
  if exists (
    select 1
    from inventory_sync_data
    where barcode is null or btrim(barcode) = ''
  ) then
    raise exception 'Kaynakta bos/null barkod var. Senkronizasyon iptal edildi.';
  end if;

  if exists (
    select 1
    from inventory_sync_data
    group by barcode
    having count(*) > 1
  ) then
    raise exception 'Kaynakta tekrarlanan barkod var. Senkronizasyon iptal edildi.';
  end if;

  if exists (
    select 1
    from public.product_variants
    where barcode is null or btrim(barcode) = ''
  ) then
    raise exception 'Hedefte bos/null barkod var. Senkronizasyon iptal edildi.';
  end if;

  if exists (
    select 1
    from public.product_variants
    group by barcode
    having count(*) > 1
  ) then
    raise exception 'Hedefte tekrarlanan barkod var. Senkronizasyon iptal edildi.';
  end if;

  -- Bir kaynak urunun barkodlari hedefte birden fazla urune dagilmis olmamali.
  if exists (
    select src.source_product_id
    from inventory_sync_data src
    join public.product_variants target_variant
      on target_variant.barcode = src.barcode
    group by src.source_product_id
    having count(distinct target_variant.product_id) > 1
  ) then
    raise exception 'Bir kaynak urun hedefte birden fazla urunle eslesiyor. Senkronizasyon iptal edildi.';
  end if;

  -- Bir hedef urun de birden fazla kaynak urune ait barkodlarla eslesmemeli.
  if exists (
    select target_variant.product_id
    from inventory_sync_data src
    join public.product_variants target_variant
      on target_variant.barcode = src.barcode
    group by target_variant.product_id
    having count(distinct src.source_product_id) > 1
  ) then
    raise exception 'Bir hedef urun birden fazla kaynak urunle eslesiyor. Senkronizasyon iptal edildi.';
  end if;
end
$validation$;

create unique index inventory_sync_data_barcode_idx
  on inventory_sync_data (barcode);
create index inventory_sync_data_product_idx
  on inventory_sync_data (source_product_id);

-- system_logs icin guncelleme oncesi degerleri sakla. Mevcut uygulamanin log
-- semasi alis fiyatini tutmadigi icin logda satis fiyati ve stok yer alir.
create temp table inventory_sync_log_data on commit drop as
select
  target_variant.barcode,
  target_variant.stock as old_stock,
  src.stock as new_stock,
  target_product.sale_price as old_price,
  src.sale_price as new_price
from inventory_sync_data src
join public.product_variants target_variant
  on target_variant.barcode = src.barcode
join public.products target_product
  on target_product.id = target_variant.product_id
where target_variant.stock is distinct from src.stock
   or target_product.sale_price is distinct from src.sale_price;

-- Eslesen barkodlarin bagli oldugu hedef urunlerde alis/satis fiyatini guncelle.
-- Validasyon sayesinde her hedef urun yalnizca bir kaynak urunle eslesir.
update public.products as target_product
set
  purchase_price = price_source.purchase_price,
  sale_price = price_source.sale_price
from (
  select distinct on (target_variant.product_id)
    target_variant.product_id as target_product_id,
    src.purchase_price,
    src.sale_price
  from inventory_sync_data src
  join public.product_variants target_variant
    on target_variant.barcode = src.barcode
  order by target_variant.product_id, src.source_product_id
) as price_source
where target_product.id = price_source.target_product_id
  and (
    target_product.purchase_price is distinct from price_source.purchase_price
    or target_product.sale_price is distinct from price_source.sale_price
  );

-- Son 15 gunluk her kaynak urun icin hedef urun eslemesini bul; yoksa urunu
-- hedefin kendi ID/sequence degeriyle olustur. Kaynak ID hedefe zorla yazilmaz.
do $new_products$
declare
  source_product record;
  target_product_id public.products.id%type;
  inserted_variant_count integer;
  total_inserted_product_count integer := 0;
  total_inserted_variant_count integer := 0;
begin
  for source_product in
    select distinct on (source_product_id)
      source_product_id,
      name,
      category,
      brand,
      source,
      purchase_price,
      sale_price,
      source_created_at
    from inventory_sync_data
    where is_recent
    order by source_product_id, barcode
  loop
    target_product_id := null;

    select target_variant.product_id
      into target_product_id
    from inventory_sync_data src
    join public.product_variants target_variant
      on target_variant.barcode = src.barcode
    where src.source_product_id = source_product.source_product_id
    limit 1;

    if target_product_id is null then
      insert into public.products (
        name,
        category,
        brand,
        source,
        purchase_price,
        sale_price,
        created_at
      ) values (
        source_product.name,
        source_product.category,
        source_product.brand,
        source_product.source,
        source_product.purchase_price,
        source_product.sale_price,
        source_product.source_created_at
      )
      returning id into target_product_id;

      total_inserted_product_count := total_inserted_product_count + 1;
    end if;

    insert into public.product_variants (
      product_id,
      size,
      color,
      stock,
      barcode
    )
    select
      target_product_id,
      src.size,
      src.color,
      src.stock,
      src.barcode
    from inventory_sync_data src
    where src.source_product_id = source_product.source_product_id
      and not exists (
        select 1
        from public.product_variants target_variant
        where target_variant.barcode = src.barcode
      )
    order by src.barcode;

    get diagnostics inserted_variant_count = row_count;
    total_inserted_variant_count :=
      total_inserted_variant_count + inserted_variant_count;
  end loop;

  raise notice 'Eklenen urun: %, eklenen varyant/barkod: %',
    total_inserted_product_count,
    total_inserted_variant_count;
end
$new_products$;

-- Kaynakta bulunan ve hedefte barkodu eslesen tum varyantlarin stoklarini
-- mutlak kaynak degerine esitle. Yeni eklenenlerde ayni deger zaten bulunur.
update public.product_variants as target_variant
set stock = src.stock
from inventory_sync_data src
where target_variant.barcode = src.barcode
  and target_variant.stock is distinct from src.stock;

-- Uygulamadaki mevcut denetim kaydini koru. Hedef projede system_logs
-- bulunmuyorsa ana senkronizasyonu bozma; yalnizca NOTICE yaz.
do $audit_log$
begin
  if to_regclass('public.system_logs') is not null then
    insert into public.system_logs (
      barcode,
      old_stock,
      new_stock,
      old_price,
      new_price
    )
    select
      barcode,
      old_stock,
      new_stock,
      old_price,
      new_price
    from inventory_sync_log_data;
  else
    raise notice 'public.system_logs bulunamadi; degisiklik loglari yazilmadi.';
  end if;
end
$audit_log$;

commit;

-- Basarili aktarimdan sonra son 15 gunluk eksik barkod sayisi 0 olmalidir.
with recent_source as (
  select pv.barcode
  from inventory_sync_source.products p
  join inventory_sync_source.product_variants pv on pv.product_id = p.id
  where p.created_at >= current_timestamp - interval '15 days'
)
select
  count(*) as son_15_gunden_hedefte_eksik_barkod
from recent_source src
left join public.product_variants target_variant
  on target_variant.barcode = src.barcode
where target_variant.id is null;
