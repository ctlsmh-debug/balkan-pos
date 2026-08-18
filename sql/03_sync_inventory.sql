-- ============================================================================
-- Balkan POS -> AuraButik stok/fiyat ve yeni urun senkronizasyon fonksiyonu
--
-- BU DOSYAYI AURABUTIK (HEDEF) SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 01_setup_source_fdw.sql calistirilmis olmali.
--
-- - Mevcut tum ortak barkodlarda AuraButik stok/alis/satis degerlerini
--   Balkan POS degerlerine esitler.
-- - Kurulum aninda son 5 dakikayi baslangic kabul eder. Bu andan sonra Balkan
--   POS'a eklenen urunlerin eksik barkodlarini AuraButik'e ekler.
-- - Baslangic zamani kalici tutuldugu icin cron gecikse bile yeni urun kacmaz.
-- - Islem idempotent ve atomiktir.
-- ============================================================================

create schema if not exists inventory_sync;

create table if not exists inventory_sync.sync_state (
  key text primary key,
  timestamp_value timestamptz not null,
  updated_at timestamptz not null default current_timestamp
);

-- Ilk kurulumda son 5 dakikada eklenenleri de kapsa. Dosya tekrar calisirsa
-- mevcut baslangic noktasi korunur ve eski urunler yeniden kapsama alinmaz.
insert into inventory_sync.sync_state (key, timestamp_value)
values ('balkan_new_products_started_at', current_timestamp - interval '5 minutes')
on conflict (key) do nothing;

-- Parametreli surum tek seferlik backfill icin de kullanilir. NULL verilirse
-- kalici baslangic noktasi okunur; tarih verilirse yalnizca o cagri icin kullanilir.
create or replace function inventory_sync.sync_balkan_to_aurabutik(
  p_new_products_started_at timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public, inventory_sync, inventory_sync_source
as $function$
declare
  new_products_started_at timestamptz;
  source_product record;
  target_product_id public.products.id%type;
  inserted_variant_count integer;
  matched_barcode_count integer := 0;
  updated_product_count integer := 0;
  updated_stock_count integer := 0;
  inserted_product_count integer := 0;
  total_inserted_variant_count integer := 0;
  audit_log_count integer := 0;
begin
  -- Ayni is onceki calismada devam ediyorsa ikinci kopyayi baslatma.
  if not pg_try_advisory_xact_lock(
    hashtextextended('inventory_sync.sync_balkan_to_aurabutik', 0)
  ) then
    return jsonb_build_object(
      'status', 'skipped',
      'reason', 'previous_run_still_active'
    );
  end if;

  if p_new_products_started_at is null then
    select timestamp_value
      into strict new_products_started_at
    from inventory_sync.sync_state
    where key = 'balkan_new_products_started_at';
  else
    new_products_started_at := p_new_products_started_at;
  end if;

  -- Uzak veriyi tek sefer okuyarak calisma boyunca tutarli bir goruntu kullan.
  -- Uzak okuma sirasinda AuraButik satislarini gereksiz yere bekletmemek icin
  -- hedef tablo kilitleri bu adimdan hemen sonra alinir.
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
    (p.created_at >= new_products_started_at) as is_new_product_candidate
  from inventory_sync_source.products p
  join inventory_sync_source.product_variants pv on pv.product_id = p.id;

  -- Hedef kontrolleri ve yazmalar boyunca AuraButik envanterini sabitle.
  lock table public.products in share row exclusive mode;
  lock table public.product_variants in share row exclusive mode;

  -- Barkod ve urun eslemelerindeki belirsizliklerde yanlis kaydi guncellemek
  -- yerine tum fonksiyon cagrisini geri al.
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

  -- Bir kaynak urun hedefte birden fazla urune dagilmis olmamali.
  if exists (
    select src.source_product_id
    from inventory_sync_data src
    join public.product_variants target_variant
      on target_variant.barcode = src.barcode
    group by src.source_product_id
    having count(distinct target_variant.product_id) > 1
  ) then
    raise exception 'Bir kaynak urun hedefte birden fazla urunle eslesiyor.';
  end if;

  -- Bir hedef urun birden fazla kaynak urunle eslesmemeli.
  if exists (
    select target_variant.product_id
    from inventory_sync_data src
    join public.product_variants target_variant
      on target_variant.barcode = src.barcode
    group by target_variant.product_id
    having count(distinct src.source_product_id) > 1
  ) then
    raise exception 'Bir hedef urun birden fazla kaynak urunle eslesiyor.';
  end if;

  create unique index inventory_sync_data_barcode_idx
    on inventory_sync_data (barcode);
  create index inventory_sync_data_product_idx
    on inventory_sync_data (source_product_id);

  select count(*)
    into matched_barcode_count
  from inventory_sync_data src
  join public.product_variants target_variant
    on target_variant.barcode = src.barcode;

  -- system_logs icin guncelleme oncesi stok ve satis fiyatini sakla.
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

  -- Ortak barkodlarin bagli oldugu hedef urunlerde fiyatlari guncelle.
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

  get diagnostics updated_product_count = row_count;

  -- Kurulum baslangicindan sonra olusturulan kaynak urunleri ekle. Kaynak ID
  -- hedefe zorla yazilmaz; hedef kendi ID/sequence degerini uretir.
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
    where is_new_product_candidate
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

      inserted_product_count := inserted_product_count + 1;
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

  -- Ortak barkodlarin stoklarini mutlak Balkan POS degerine esitle.
  update public.product_variants as target_variant
  set stock = src.stock
  from inventory_sync_data src
  where target_variant.barcode = src.barcode
    and target_variant.stock is distinct from src.stock;

  get diagnostics updated_stock_count = row_count;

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

    get diagnostics audit_log_count = row_count;
  end if;

  return jsonb_build_object(
    'status', 'ok',
    'new_products_started_at', new_products_started_at,
    'matched_barcodes', matched_barcode_count,
    'updated_products', updated_product_count,
    'updated_stocks', updated_stock_count,
    'inserted_products', inserted_product_count,
    'inserted_variants', total_inserted_variant_count,
    'audit_logs', audit_log_count,
    'finished_at', current_timestamp
  );
end
$function$;

revoke all on function inventory_sync.sync_balkan_to_aurabutik(timestamptz)
  from public;

-- Cron ve normal manuel kullanim icin parametresiz guvenli sarmalayici.
create or replace function inventory_sync.sync_balkan_to_aurabutik()
returns jsonb
language sql
security definer
set search_path = pg_catalog, inventory_sync
as $wrapper$
  select inventory_sync.sync_balkan_to_aurabutik(null::timestamptz);
$wrapper$;

revoke all on function inventory_sync.sync_balkan_to_aurabutik() from public;

-- Kurulum kontrolu ve ilk manuel calistirma.
select inventory_sync.sync_balkan_to_aurabutik();
