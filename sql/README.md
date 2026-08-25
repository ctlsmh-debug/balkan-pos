# Çift yönlü Supabase envanter senkronizasyonu

Bu paket iki Supabase projesi arasında **asimetrik çift yönlü** senkronizasyon kurar. Balkan POS envanterin ana kaynağıdır; AuraButik yalnızca yeni sipariş hareketlerini Balkan POS'a gönderir.

## Akış ve zamanlama

### Her 5 dakikada: Balkan POS → AuraButik

- Ortak barkodlarda AuraButik `stock` değeri Balkan POS `stock` değerine **eşitlenir**; stoklar toplanmaz.
- Ortak barkodların bağlı olduğu üründe AuraButik `purchase_price` ve `sale_price` değerleri Balkan POS'a eşitlenir.
- Kurulum sırasında Balkan POS'a son 5 dakikada eklenmiş ürünler ve kurulumdan sonra eklenecek tüm yeni ürünler AuraButik'e aktarılır.
- Yeni ürün için hedefte kendi `products.id` değeri üretilir; varyantlar barkoda göre eklenir.
- AuraButik'ten ürün silinmez.

Yeni ürünlerde yalnızca kayan bir “son 5 dakika” filtresi kullanmak cron geciktiğinde ürün kaçırabilir. Bunun yerine ilk kurulum zamanı `inventory_sync.sync_state` içinde `şimdi - 5 dakika` olarak saklanır. Job her 5 dakikada çalışır ve bu başlangıçtan sonraki eksikleri idempotent olarak tamamlar. Böylece gecikme/kesinti ürün kaybettirmez.

### Her 1 dakikada: AuraButik siparişi → Balkan POS stok düşümü

- AuraButik'te oluşan yeni `sale_items` satırları okunur.
- İlgili barkodun Balkan POS stoğundan sipariş miktarı düşülür.
- Her AuraButik sipariş satırı kaynak `sale_items.id` değeriyle `processed_aurabutik_sale_items` tablosuna kaydedilir ve **yalnızca bir kez** uygulanır.
- Balkan POS'ta barkod bulunamazsa diğer siparişler devam eder; hatalı satır kaydedilir ve sonraki dakikada yeniden denenir.
- AuraButik stok değeri Balkan POS'a doğrudan kopyalanmaz. Yalnızca sipariş hareketi gönderilir; böylece iki tarafın birbirinin stok değerini sürekli ezdiği bir döngü oluşmaz.

Sonuçta Balkan POS stok için ana kaynaktır. AuraButik siparişi normal koşullarda yaklaşık 1 dakika içinde Balkan POS'a uygulanır; sonraki 5 dakikalık envanter job'ı güncel Balkan POS stoğunu tekrar AuraButik'e taşır.

## Stok tutarlılığı garantisi

Bu yapı iki ayrı veritabanı arasında `pg_cron` ve FDW ile çalışan **eventual consistency** modelidir; dağıtık tek transaction değildir. Bu nedenle her an yüzde 100 eşit stok garantisi vermez:

- AuraButik siparişi ile 1 dakikalık Balkan POS aktarımı arasında kısa süreli fark oluşur.
- 5 dakikalık envanter job'ı sipariş aktarımından hemen önce çalışırsa AuraButik kısa süre eski Balkan POS stok değerini görebilir; sipariş job'ı ve sonraki envanter job'ı sonrasında tekrar yakınsar.
- FDW bağlantısı veya cron geçici olarak hata verirse senkronizasyon gecikir; job sonraki periyotta yeniden dener.
- İki mağazada aynı anda son ürün satılıyorsa kısa gecikme nedeniyle oversell riski tamamen sıfırlanamaz.

Çift düşümü önlemek için AuraButik `sale_items.id` kayıtları Balkan POS'ta kalıcı olarak işaretlenir. Job çakışmaları advisory lock ile engellenir, eksik barkodlar hata tablosuna alınır ve cron sonuçları izlenebilir. Kesin anlık stok/oversell koruması gerekiyorsa iki satış kanalı aynı merkezi stok servisine transaction sırasında rezervasyon yaptırmalı veya tek Supabase veritabanını kullanmalıdır.

## Beklenen tablo şeması

SQL'ler iki projede de mevcut Balkan POS şemasının bulunduğunu varsayar:

- `products`: `id`, `name`, `category`, `brand`, `source`, `purchase_price`, `sale_price`, `created_at`
- `product_variants`: `id`, `product_id`, `size`, `color`, `stock`, `barcode`
- `sales`: en az `id`, `created_at`
- `sale_items`: en az `id`, `sale_id`, `barcode`, `qty`
- Opsiyonel `system_logs`: `barcode`, `old_stock`, `new_stock`, `old_price`, `new_price`

AuraButik sipariş tabloları `orders/order_items` gibi farklı isim veya kolon kullanıyorsa 05 ve 06 numaralı dosyalar çalıştırılmadan önce uyarlanmalıdır.

## Kurulum sırası

Önce iki projenin de yedeğini alın.

### A. AuraButik Supabase SQL Editor

1. [`01_setup_source_fdw.sql`](./01_setup_source_fdw.sql)
   - Kaynak olarak **Balkan POS Session pooler** bilgilerini girin.
   - Port `5432` kullanın; `6543` kullanmayın.
2. [`02_preview_inventory_sync.sql`](./02_preview_inventory_sync.sql)
   - Mükerrer/boş barkod sonucu çıkmamalı.
   - Son 5 dakikalık yeni ürün listesini kontrol edin.
3. [`03_sync_inventory.sql`](./03_sync_inventory.sql)
   - Kalıcı senkronizasyon fonksiyonunu kurar ve ilk kez manuel çalıştırır.
   - Sonuç JSON'unda `status: "ok"` beklenir.
4. [`03a_backfill_last_3_days_once.sql`](./03a_backfill_last_3_days_once.sql) — **yalnızca bir kez**
   - Balkan POS'ta son 3 günde oluşturulmuş ve AuraButik'te barkodu bulunmayan ürün/varyantları aktarır.
   - Kalıcı 5 dakikalık ayarı değiştirmez.
   - Son kontrolde eksik ürün ve barkod sayılarının `0` olması beklenir.
5. [`04_schedule_inventory_sync_5min.sql`](./04_schedule_inventory_sync_5min.sql)
   - Envanter fonksiyonunu `*/5 * * * *` ile 5 dakikada bir planlar.

### B. Balkan POS Supabase SQL Editor

6. [`05_setup_aurabutik_orders_fdw_on_balkan.sql`](./05_setup_aurabutik_orders_fdw_on_balkan.sql)
   - Kaynak olarak **AuraButik Session pooler** bilgilerini girin.
   - AuraButik'ten yalnızca `sales` ve `sale_items` tablolarını foreign table olarak içe aktarır.
7. [`06_install_aurabutik_order_pull.sql`](./06_install_aurabutik_order_pull.sql)
   - Siparişleri tam bir kez uygulayan fonksiyon ve takip tablolarını kurar.
   - Kurulum anındaki yarışı önlemek için ilk aktivasyonda son 1 dakikayı kapsar; eski siparişleri topluca işlemez.
8. [`07_schedule_order_stock_pull_1min.sql`](./07_schedule_order_stock_pull_1min.sql)
   - Sipariş kontrolünü `* * * * *` ile dakikada bir planlar.

## İzleme ve test

- AuraButik'te [`08a_monitor_aurabutik_inventory_job.sql`](./08a_monitor_aurabutik_inventory_job.sql)
- Balkan POS'ta [`08b_monitor_balkan_order_job.sql`](./08b_monitor_balkan_order_job.sql)
- AuraButik ürün aktarımı için tek çıktılı ayrıntılı teşhis: [`10_diagnose_aurabutik_product_sync.sql`](./10_diagnose_aurabutik_product_sync.sql)

Teşhis raporu cron tanımını, son 20 cron çalışmasını, FDW bağlantısını, kalıcı başlangıç tarihini, mükerrer barkodları ve AuraButik'te eksik kalan ilk 100 barkodu gösterir. `source_connection_ok: false` ise `source_connection_error`, cron satırı `failed` ise `return_message` alanı kontrol edilmelidir.

Raporda `missing_barcodes_since_sync_start = 0`, fakat `missing_barcodes_any_age > 0` ise job sağlıklıdır ve eksikler otomasyonun başlangıç tarihinden eskidir. Bu kayıtların tamamını tek seferde aktarmak için AuraButik'te [`03b_backfill_all_missing_once.sql`](./03b_backfill_all_missing_once.sql) çalıştırılabilir. Dosya kalıcı 5 dakikalık ayarı değiştirmez ve tekrar çalıştırıldığında barkod bazında idempotenttir.

Önerilen test:

1. Balkan POS'ta test barkodunun iki projedeki başlangıç stokunu not edin.
2. AuraButik'te bu barkoddan 1 adet test siparişi oluşturun.
3. Bir dakika sonra Balkan POS'taki stok ve `processed_aurabutik_sale_items` kaydını kontrol edin.
4. Beş dakika sonra iki projenin stoklarının Balkan POS'taki güncel değerde eşitlendiğini doğrulayın.
5. Aynı sipariş satırının tekrar stok düşmediğini kontrol edin.

## İade ve değişim sınırı

Mevcut 1 dakikalık ters akış yalnızca kullanıcının istediği **yeni sipariş stok düşümünü** yapar. AuraButik'te daha sonra sipariş satırı silinirse, iade yapılırsa veya değişimle yeni satırlar oluşturulursa eski hareketi otomatik geri almaz. İade/değişimlerin de Balkan POS'a yansıması isteniyorsa bunlar için ayrıca hareket tabanlı olay/ledger senkronizasyonu eklenmelidir.

## Güvenlik ve işletim notları

- Gerçek DB parolalarını SQL dosyalarına veya Git'e kaydetmeyin.
- Native `postgres_fdw` user mapping kaynak DB parolasını hedef veritabanında tutar. Erişimi yalnızca yönetici rollerine verin.
- Supabase database parolası sıfırlanırsa mevcut FDW mapping otomatik güncellenmez. AuraButik'teki Balkan POS mapping'i ve gerekiyorsa Balkan POS'taki AuraButik mapping'i yeni parola ile ayrıca güncellenmelidir.
- `barcode` iki projede de tekil olmalıdır. Mükerrer veya boş barkod varsa envanter fonksiyonu yanlış kayıt güncellemek yerine durur.
- İşler `pg_cron` ile veritabanı içinde çalışır. Monitor dosyalarındaki `cron.job_run_details` sonuçlarını düzenli kontrol edin.
- [`09_cleanup_sync.sql`](./09_cleanup_sync.sql) bütün job, bağlantı, takip kaydı ve fonksiyonları kaldırır. Otomasyon devam ederken çalıştırmayın.
