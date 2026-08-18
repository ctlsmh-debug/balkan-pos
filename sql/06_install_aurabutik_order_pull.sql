-- ============================================================================
-- AuraButik'te olusan yeni siparisleri Balkan POS stoklarina uygula
--
-- BU DOSYAYI BALKAN POS SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- On kosul: 05_setup_aurabutik_orders_fdw_on_balkan.sql basarili olmali.
--
-- Her AuraButik sale_items satiri ID bazinda yalnizca bir kez islenir. Boylece
-- cron tekrar calissa dahi Balkan POS stogu ikinci kez dusmez.
-- ============================================================================

create schema if not exists inventory_sync;

create table if not exists inventory_sync.sync_state (
  key text primary key,
  timestamp_value timestamptz not null,
  updated_at timestamptz not null default current_timestamp
);

create table if not exists inventory_sync.processed_aurabutik_sale_items (
  source_sale_item_id text primary key,
  source_sale_id text not null,
  barcode text not null,
  qty integer not null check (qty > 0),
  source_created_at timestamptz not null,
  processed_at timestamptz not null default current_timestamp
);

create table if not exists inventory_sync.aurabutik_order_sync_errors (
  source_sale_item_id text primary key,
  source_sale_id text,
  barcode text,
  qty text,
  source_created_at timestamptz,
  error_message text not null,
  attempt_count integer not null default 1,
  first_seen_at timestamptz not null default current_timestamp,
  last_seen_at timestamptz not null default current_timestamp
);

-- Kurulum sirasinda olusabilecek siparisi kacirmamak icin son 1 dakikayi da
-- kapsa. Dosya tekrar calistirilirsa ilk aktivasyon zamani degismez.
insert into inventory_sync.sync_state (key, timestamp_value)
values ('aurabutik_orders_started_at', current_timestamp - interval '1 minute')
on conflict (key) do nothing;

create or replace function inventory_sync.pull_aurabutik_orders_to_balkan()
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, public, inventory_sync, aurabutik_order_source
as $function$
declare
  orders_started_at timestamptz;
  source_item record;
  old_stock public.product_variants.stock%type;
  new_stock public.product_variants.stock%type;
  item_qty integer;
  processed_count integer := 0;
  failed_count integer := 0;
begin
  -- Ayni dakikada iki job ust uste binse bile tek isleyici calissin.
  if not pg_try_advisory_xact_lock(
    hashtextextended('inventory_sync.pull_aurabutik_orders_to_balkan', 0)
  ) then
    return jsonb_build_object(
      'status', 'skipped',
      'reason', 'previous_run_still_active'
    );
  end if;

  select timestamp_value
    into strict orders_started_at
  from inventory_sync.sync_state
  where key = 'aurabutik_orders_started_at';

  for source_item in
    select
      sale_item.id::text as source_sale_item_id,
      sale.id::text as source_sale_id,
      sale_item.barcode,
      sale_item.qty,
      sale.created_at as source_created_at
    from aurabutik_order_source.sales sale
    join aurabutik_order_source.sale_items sale_item
      on sale_item.sale_id = sale.id
    where sale.created_at >= orders_started_at
      and not exists (
        select 1
        from inventory_sync.processed_aurabutik_sale_items processed
        where processed.source_sale_item_id = sale_item.id::text
      )
    order by sale.created_at, sale_item.id
  loop
    begin
      item_qty := source_item.qty::integer;

      if item_qty <= 0 then
        raise exception 'Gecersiz siparis miktari: %', source_item.qty;
      end if;

      if source_item.barcode is null or btrim(source_item.barcode) = '' then
        raise exception 'Siparis satirinda barkod bos/null';
      end if;

      -- STRICT: Barkod yoksa veya birden fazlaysa bu satir hata tablosuna gider;
      -- diger siparis satirlarinin islenmesini engellemez.
      select stock
        into strict old_stock
      from public.product_variants
      where barcode = source_item.barcode
      for update;

      update public.product_variants
      set stock = stock - item_qty
      where barcode = source_item.barcode
      returning stock into strict new_stock;

      insert into inventory_sync.processed_aurabutik_sale_items (
        source_sale_item_id,
        source_sale_id,
        barcode,
        qty,
        source_created_at
      ) values (
        source_item.source_sale_item_id,
        source_item.source_sale_id,
        source_item.barcode,
        item_qty,
        source_item.source_created_at
      );

      delete from inventory_sync.aurabutik_order_sync_errors
      where source_sale_item_id = source_item.source_sale_item_id;

      processed_count := processed_count + 1;
    exception
      when others then
        insert into inventory_sync.aurabutik_order_sync_errors (
          source_sale_item_id,
          source_sale_id,
          barcode,
          qty,
          source_created_at,
          error_message
        ) values (
          source_item.source_sale_item_id,
          source_item.source_sale_id,
          source_item.barcode,
          source_item.qty::text,
          source_item.source_created_at,
          sqlerrm
        )
        on conflict (source_sale_item_id) do update
        set
          error_message = excluded.error_message,
          attempt_count = inventory_sync.aurabutik_order_sync_errors.attempt_count + 1,
          last_seen_at = current_timestamp;

        failed_count := failed_count + 1;
    end;
  end loop;

  return jsonb_build_object(
    'status', 'ok',
    'orders_started_at', orders_started_at,
    'processed_items', processed_count,
    'failed_items', failed_count,
    'finished_at', current_timestamp
  );
end
$function$;

revoke all on function inventory_sync.pull_aurabutik_orders_to_balkan() from public;

-- Kurulum kontrolu ve ilk manuel calistirma.
select inventory_sync.pull_aurabutik_orders_to_balkan();

-- Hata varsa burada gorunur. Eksik barkod daha sonra Balkan POS'a eklendiginde
-- sonraki cron denemesi siparis satirini otomatik yeniden isler.
select *
from inventory_sync.aurabutik_order_sync_errors
order by last_seen_at desc;
