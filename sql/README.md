# Supabase envanter senkronizasyonu

Bu SQL'ler `balkan-pos` uygulamasındaki normalize tablo yapısına göre hazırlanmıştır:

- `products`: `id`, `name`, `category`, `brand`, `source`, `purchase_price`, `sale_price`, `created_at`
- `product_variants`: `id`, `product_id`, `size`, `color`, `stock`, `barcode`
- `system_logs`: `barcode`, `old_stock`, `new_stock`, `old_price`, `new_price`

## Varsayılan yön

- **Kaynak:** Balkan POS Supabase
- **Hedef:** AuraButik Supabase

SQL her zaman **çalıştırıldığı Supabase projesini hedef** kabul eder. Yön ters olacaksa dosyaları Balkan POS projesinde çalıştırıp FDW bağlantısını AuraButik'e yöneltin.

GitHub'daki uygulama kodu iki farklı Supabase veritabanını doğrudan birbirine bağlamaz. Bu nedenle iki Postgres veritabanı arasında `postgres_fdw` kullanılır.

## Ne yapar?

1. Kaynak ve hedefte aynı `barcode` bulunan bütün varyantların hedef `stock` değerini kaynak değere **eşitler**. Stokları toplamaz.
2. Eşleşen barkodun bağlı olduğu hedef üründe `purchase_price` ve `sale_price` değerlerini kaynağa eşitler.
3. Kaynakta son 15 gün içinde (`current_timestamp - interval '15 days'` sonrasında) oluşturulan ürünleri dikkate alır; hedefte eksik barkodları ekler.
4. Ürün hedefte hiç yoksa `products` kaydını hedefin kendi ID değeriyle oluşturur, ardından varyantları ekler.
5. Hedeften ürün veya varyant silmez.
6. Hedefte `system_logs` varsa stok ve satış fiyatı değişikliklerini bu tabloya yazar.
7. Hata halinde transaction tamamen geri alınır. Aynı senkronizasyon tekrar güvenle çalıştırılabilir.

## Çalıştırma sırası

Tüm dosyaları **hedef AuraButik Supabase > SQL Editor** içinde sırayla çalıştırın:

1. [`01_setup_source_fdw.sql`](./01_setup_source_fdw.sql)
   - Yer tutucuları kaynak projenin **Session pooler** bağlantı bilgileriyle değiştirin.
   - Port `5432` kullanın; transaction pooler portu `6543` bu iş için uygun değildir.
   - Gerçek parolayı Git'e veya bu repodaki dosyaya kaydetmeyin.
2. [`02_preview_inventory_sync.sql`](./02_preview_inventory_sync.sql)
   - İlk sorguda mükerrer/boş barkod çıkmamalı.
   - Özet ve yeni ürün listesini kontrol edin.
3. Hedef veritabanının yedeğini alın.
4. [`03_sync_inventory.sql`](./03_sync_inventory.sql)
   - Stok ve fiyat güncellemelerini yapar, son 15 günlük eksikleri ekler.
   - Son sorgudaki `son_15_gunden_hedefte_eksik_barkod` değeri `0` olmalı.
5. Tek seferlik aktarım ise [`04_cleanup_source_fdw.sql`](./04_cleanup_source_fdw.sql) çalıştırın.

## Bağlantı notu

Supabase `postgres_fdw` uzantısını destekler. Doğrudan bağlantı (`db.PROJECT_REF.supabase.co:5432`) IPv6 gerektirebilir. Bağlantı kurulamazsa kaynak projenin **Connect > Session pooler** host, port, veritabanı ve kullanıcı değerlerini olduğu gibi kullanın.

## Güvenlik ve veri kuralları

- İlk gerçek çalıştırmadan önce hedef yedeği alın.
- İki tabloda da `barcode` değerlerinin tekil olması gerekir. SQL mükerrer veya boş barkod görürse işlem yapmadan durur.
- Bir kaynak ürünün barkodları hedefte birden fazla ürüne dağılmışsa veya tersi olmuşsa işlem yanlış eşleme yapmamak için durur.
- Yeni ürün filtresi `products.created_at` kolonunu kullanır. Kolon yoksa önce her iki projeye de bu kolonun doğru varsayılan değerle eklenmesi gerekir.
- Kaynak DB parolası native `postgres_fdw` user mapping içinde tutulur. Sürekli senkronizasyon gerekmiyorsa işlemden sonra cleanup dosyasını çalıştırın.
- Düzenli otomasyon düşünülüyorsa doğrudan SQL dosyasına parola koymak yerine ayrı bir ETL/Edge Function ve secret yönetimi tercih edilmelidir.
