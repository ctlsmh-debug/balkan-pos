-- ============================================================================
-- Opsiyonel guvenlik temizligi
--
-- Senkronizasyon tek seferlikse HEDEF projenin SQL Editor'unde calistirin.
-- Foreign server ile user mapping silindiginde kaynak DB sifresi de hedefteki
-- FDW tanimindan kaldirilir. postgres_fdw eklentisi diger kullanimlar icin
-- silinmez.
-- ============================================================================

drop schema if exists inventory_sync_source cascade;
drop server if exists inventory_sync_source_server cascade;
