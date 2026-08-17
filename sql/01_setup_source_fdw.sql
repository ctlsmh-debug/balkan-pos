-- ============================================================================
-- Supabase projeleri arasi baglanti (bir kez calistirilir)
--
-- BU DOSYAYI HEDEF PROJENIN SQL EDITOR'UNDE CALISTIRIN.
-- Varsayilan yon: Balkan POS (kaynak) -> AuraButik (hedef).
--
-- Asagidaki 5 yer tutucuyu Supabase > Connect > Session pooler bilgilerindeki
-- degerlerle degistirin. Session pooler portu 5432'dir; transaction pooler
-- (6543) kullanmayin.
--
--   KAYNAK_HOST
--   KAYNAK_PORT              (genellikle 5432)
--   KAYNAK_DB                (genellikle postgres)
--   KAYNAK_KULLANICI         (ornegin postgres.PROJECT_REF)
--   KAYNAK_DB_SIFRESI
--
-- UYARI: Gercek sifreyi bu dosyaya kaydetmeyin veya Git'e commit etmeyin.
-- ============================================================================

create schema if not exists extensions;
create extension if not exists postgres_fdw with schema extensions;

-- Tekrar calistirilabilmesi icin onceki gecici baglantiyi temizle.
drop schema if exists inventory_sync_source cascade;
drop server if exists inventory_sync_source_server cascade;

create schema inventory_sync_source;

create server inventory_sync_source_server
  foreign data wrapper postgres_fdw
  options (
    host 'KAYNAK_HOST',
    port 'KAYNAK_PORT',
    dbname 'KAYNAK_DB',
    sslmode 'require',
    fetch_size '10000'
  );

create user mapping for current_user
  server inventory_sync_source_server
  options (
    user 'KAYNAK_KULLANICI',
    password 'KAYNAK_DB_SIFRESI'
  );

import foreign schema public
  limit to (products, product_variants)
  from server inventory_sync_source_server
  into inventory_sync_source;

-- Baglanti ve beklenen kolonlar icin hizli kontrol.
select
  (select count(*) from inventory_sync_source.products) as kaynak_urun_sayisi,
  (select count(*) from inventory_sync_source.product_variants) as kaynak_varyant_sayisi;
