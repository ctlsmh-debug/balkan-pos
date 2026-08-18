-- ============================================================================
-- AuraButik siparislerini Balkan POS'tan okuyabilmek icin ters FDW baglantisi
--
-- BU DOSYAYI BALKAN POS SUPABASE SQL EDITOR'UNDE CALISTIRIN.
-- Asagidaki yer tutuculara AURABUTIK Supabase > Connect > Session pooler
-- bilgilerini girin. Port 5432 kullanin; 6543 kullanmayin.
--
--   AURABUTIK_HOST
--   AURABUTIK_PORT              (genellikle 5432)
--   AURABUTIK_DB                (genellikle postgres)
--   AURABUTIK_KULLANICI         (ornegin postgres.PROJECT_REF)
--   AURABUTIK_DB_SIFRESI
--
-- Gercek sifreyi bu dosyaya kaydetmeyin veya Git'e commit etmeyin.
-- ============================================================================

create schema if not exists extensions;
create extension if not exists postgres_fdw with schema extensions;

drop schema if exists aurabutik_order_source cascade;
drop server if exists aurabutik_order_source_server cascade;

create schema aurabutik_order_source;

create server aurabutik_order_source_server
  foreign data wrapper postgres_fdw
  options (
    host 'AURABUTIK_HOST',
    port 'AURABUTIK_PORT',
    dbname 'AURABUTIK_DB',
    sslmode 'require',
    fetch_size '1000'
  );

create user mapping for current_user
  server aurabutik_order_source_server
  options (
    user 'AURABUTIK_KULLANICI',
    password 'AURABUTIK_DB_SIFRESI'
  );

-- Iki projede de Balkan POS'taki siparis semasi kullaniliyor varsayilmistir:
-- sales(id, created_at) ve sale_items(id, sale_id, barcode, qty, ...).
import foreign schema public
  limit to (sales, sale_items)
  from server aurabutik_order_source_server
  into aurabutik_order_source;

select
  (select count(*) from aurabutik_order_source.sales) as aurabutik_siparis_sayisi,
  (select count(*) from aurabutik_order_source.sale_items) as aurabutik_siparis_satiri_sayisi;
