<template>
  <div class="inventory-container">
    <div class="header-row">
      <h2 class="section-title">ENVANTER DURUMU</h2>
      
      <div class="filters-wrapper">
        <select v-model="brandFilter" class="brand-filter">
          <option value="">TÜM MARKALAR</option>
          <option v-for="brand in brands" :key="brand.id" :value="brand.name">
            {{ brand.name }}
          </option>
        </select>

        <div class="search-box">
          <input v-model="searchQuery" type="text" placeholder="ÜRÜN ADI VEYA BARKOD İLE ARA..." />
        </div>
      </div>
    </div>

    <div class="modal-overlay" v-if="message" @click.self="message = ''">
      <div class="modal-content">
        <h2 style="font-family: 'Playfair Display', serif; margin-bottom: 20px;">BİLGİLENDİRME</h2>
        <p style="font-weight: 600; font-size: 1rem; margin-bottom: 30px; line-height: 1.5;">{{ message }}</p>
        <button @click="message = ''" style="width: 100%; padding: 15px; background: #000; color: #fff; border: none; font-weight: 700; cursor: pointer;">TAMAM</button>
      </div>
    </div>
    
    <div class="table-wrapper">
      <table class="aura-table">
        <thead>
          <tr>
            <th>ID</th>
            <th>Ürün Adı</th>
            <th>Marka</th>
            <th>Renk & Beden</th>
            <th style="text-align: center;">Mevcut Stok</th>
            <th style="text-align: right;">Alış Fiyatı (₺)</th>
            <th style="text-align: right;">Satış Fiyatı (₺)</th>
            <th>Barkod</th>
            <th>İşlem</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="item in paginatedInventory" :key="item.barcode">
            <td>#{{ item.id }}</td>
            <td class="fw-bold">{{ item.name }}</td>
            <td style="font-weight: 600; color: #555;">{{ item.brand }}</td>
            <td><span style="font-weight:700; color:#000;">{{ item.color !== '-' ? item.color : '' }}</span> {{ item.size }}</td>
            <td style="text-align: center;">
              <input type="number" v-model.number="item.stock" class="inline-input stock-input" min="0" />
            </td>
            <td style="text-align: right;">
              <input type="number" v-model.number="item.purchase_price" class="inline-input price-input" min="0" /> ₺
            </td>
            <td style="text-align: right;">
              <input type="number" v-model.number="item.sale_price" class="inline-input price-input" min="0" /> ₺
            </td>
            <td class="barcode-text">{{ item.barcode }}</td>
            <td>
              <div class="action-buttons">
                <button @click="updateItem(item)" class="action-btn">GÜNCELLE</button>
                <button @click="printLabel(item)" class="action-btn print-btn">ETİKET BAS</button>
                <button @click="deleteItem(item)" class="action-btn delete-btn">SİL</button>
              </div>
            </td>
          </tr>
          <tr v-if="paginatedInventory.length === 0">
            <td colspan="9" class="empty-state">ARAMAYA UYGUN ÜRÜN BULUNAMADI.</td>
          </tr>
        </tbody>
      </table>
    </div>

    <div class="pagination-container" v-if="totalPages > 1">
      <div class="pagination-info">Toplam <strong>{{ searchedInventory.length }}</strong> üründen <strong>{{ startIndex + 1 }} - {{ endIndex }}</strong> arası gösteriliyor.</div>
      <div class="pagination-buttons">
        <button :disabled="currentPage === 1" @click="currentPage--" class="page-btn">ÖNCEKİ</button>
        <span class="page-numbers">SAYFA {{ currentPage }} / {{ totalPages }}</span>
        <button :disabled="currentPage === totalPages" @click="currentPage++" class="page-btn">SONRAKİ</button>
      </div>
    </div>

  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted } from 'vue';
import JsBarcode from 'jsbarcode'; 

const inventory = ref([]);
const brands = ref([]); 
const searchQuery = ref('');
const brandFilter = ref(''); 
const message = ref('');

const currentPage = ref(1);
const itemsPerPage = ref(10); 

const fetchBrands = async () => {
  try {
    const response = await fetch('/api/brands');
    brands.value = await response.json();
  } catch (error) { console.error("Markalar çekilemedi:", error); }
};

const fetchInventory = async () => {
  try {
    const response = await fetch('/api/inventory');
    const data = await response.json();
    inventory.value = data.map(item => ({ 
      ...item, 
      stock: item.stock || 0, 
      purchase_price: item.purchase_price || 0,
      sale_price: item.sale_price || 0 
    }));
  } catch (error) { console.error("Envanter çekilemedi:", error); }
};

const searchedInventory = computed(() => {
  let result = inventory.value;
  if (brandFilter.value !== '') result = result.filter(item => item.brand === brandFilter.value);
  if (searchQuery.value !== '') {
    const lowerQ = searchQuery.value.toLowerCase();
    result = result.filter(item => item.name.toLowerCase().includes(lowerQ) || item.barcode.toLowerCase().includes(lowerQ));
  }
  return result;
});

watch([searchQuery, brandFilter], () => { currentPage.value = 1; });

const totalPages = computed(() => Math.ceil(searchedInventory.value.length / itemsPerPage.value) || 1);
const startIndex = computed(() => (currentPage.value - 1) * itemsPerPage.value);
const endIndex = computed(() => {
  const end = startIndex.value + itemsPerPage.value;
  return end > searchedInventory.value.length ? searchedInventory.value.length : end;
});
const paginatedInventory = computed(() => searchedInventory.value.slice(startIndex.value, startIndex.value + itemsPerPage.value));

const updateItem = async (item) => {
  try {
    const response = await fetch('/api/inventory/update', {
      method: 'PUT', headers: { 'Content-Type': 'application/json' }, 
      body: JSON.stringify({ 
        id: item.id, 
        barcode: item.barcode, 
        stock: item.stock, 
        purchase_price: item.purchase_price,
        sale_price: item.sale_price 
      })
    });
    const data = await response.json();
    if (data.success) { message.value = `✓ BARKOD: ${item.barcode} | GÜNCELLENDİ.`; await fetchInventory(); }
  } catch (error) { console.error("Güncelleme Hatası:", error); }
};

const deleteItem = async (item) => {
  if (!confirm(`${item.name} (${item.size}) ürününü kalıcı olarak silmek istediğinize emin misiniz?`)) return;
  try {
    const response = await fetch(`/api/inventory/${item.barcode}`, { method: 'DELETE' });
    const data = await response.json();
    if (data.success) {
      message.value = '✓ ÜRÜN BAŞARIYLA SİLİNDİ.';
      await fetchInventory();
    }
  } catch (error) { console.error("Silme Hatası:", error); }
};

// ADDPRODUCT İLE BİREBİR AYNI OLAN YENİ ETİKET BASMA FONKSİYONU
const printLabel = async (item) => {
  const qtyStr = prompt(`${item.name} (${item.size}) için kaç adet etiket basılsın?`, "1");
  if (qtyStr === null) return; 
  
  const qty = parseInt(qtyStr, 10);
  if (isNaN(qty) || qty <= 0) { alert("Geçerli bir adet girmediniz."); return; }

  let s = { width: 80, height: 50, margin: 2, show_brand: 0, show_name: 1, show_size: 1, show_price: 1, brand_font_size: 16, name_font_size: 12, price_font_size: 20 };
  try {
    const res = await fetch('/api/settings/label');
    const data = await res.json();
    if (data && data.id) s = data;
  } catch (err) { console.error("Etiket ayarları çekilemedi, varsayılan kullanılacak."); }

  const rawInstallment = item.sale_price * 1.08;
  const installmentPrice = Math.floor(rawInstallment / 5) * 5;

  const canvas = document.createElement('canvas');
  JsBarcode(canvas, item.barcode, { format: "CODE128", width: 1.5, height: 35, displayValue: true, fontSize: 12, fontOptions: "bold", margin: 0 });
  const barcodeUrl = canvas.toDataURL("image/png");

  let labelsHtml = '';
  for (let i = 0; i < qty; i++) {
    labelsHtml += `
      <div class="label">
        ${s.show_price ? `
          <div class="price-section" style="font-size: ${s.price_font_size}px;">
            <div>Tek Çekim : ${item.sale_price} ₺</div>
            <div>Taksitli Fiyat : ${installmentPrice} ₺</div>
          </div>
        ` : ''}

        ${s.show_name || s.show_size ? `
          <div class="product-name" style="font-size: ${s.name_font_size}px;">
            ${s.show_name ? item.name : ''}${s.show_name && s.show_size ? ';' : ''}${s.show_size ? item.size : ''}
          </div>
        ` : ''}
        
        <img class="barcode-img" style="max-width: ${s.width - (s.margin * 2)}mm; max-height: ${(s.height / 3)}mm;" src="${barcodeUrl}" />
      </div>
    `;
  }

  if (!labelsHtml) return;
  const printWindow = window.open('', '_blank', 'width=400,height=400');
  printWindow.document.write(`
    <html>
      <head>
        <title>Etiket Yazdır</title>
        <style>
          @page { size: ${s.width}mm ${s.height}mm landscape; margin: 0; } 
          body { margin: 0; padding: 0; font-family: 'Arial', sans-serif; text-align: center; color: #000; } 
          .label { 
            width: ${s.width}mm; 
            height: ${s.height}mm; 
            display: flex; 
            flex-direction: column; 
            justify-content: center; 
            align-items: center; 
            page-break-after: always; 
            box-sizing: border-box; 
            padding: ${s.margin}mm; 
            overflow: hidden;
          } 
          .price-section { font-weight: 900; line-height: 1.2; margin-bottom: 6px; }
          .product-name { font-weight: 700; margin-bottom: 6px; letter-spacing: 0.5px; } 
        </style>
      </head>
      <body>${labelsHtml}</body>
    </html>
  `);
  printWindow.document.close(); printWindow.focus();
  setTimeout(() => { printWindow.print(); printWindow.close(); }, 500);
};

onMounted(() => { fetchBrands(); fetchInventory(); });
</script>

<style scoped>
.inventory-container { width: 100%; padding-bottom: 50px; }
.header-row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 20px; }
.section-title { font-family: 'Playfair Display', serif; color: #000000; font-size: 1.25rem; margin: 0; text-transform: uppercase; letter-spacing: 1px; font-weight: 600; }

.filters-wrapper { display: flex; gap: 15px; align-items: center; }
.brand-filter { padding: 10px 12px; border: 2px solid #a0a0a0; font-size: 0.8rem; font-weight: 700; outline: none; background: #ffffff; color: #000; cursor: pointer; transition: all 0.3s; }
.brand-filter:focus { border-color: #000; box-shadow: 0 4px 10px rgba(0,0,0,0.1); }
.search-box input { width: 300px; padding: 10px 12px; border: 2px solid #a0a0a0; font-size: 0.8rem; font-weight: 700; outline: none; background: #ffffff; color: #000; transition: all 0.3s;}
.search-box input:focus { border-color: #000; box-shadow: 0 4px 10px rgba(0,0,0,0.1); }
.search-box input::placeholder { color: #888888; font-weight: 500;}

.table-wrapper { width: 100%; border: 1px solid #000000; }
.aura-table { width: 100%; border-collapse: collapse; text-align: left; background: #ffffff; }
.aura-table th, .aura-table td { padding: 10px 15px; border-bottom: 1px solid #e0e0e0; font-size: 0.85rem; color: #000000; vertical-align: middle; }
.aura-table th { font-weight: 700; text-transform: uppercase; letter-spacing: 1px; background-color: #f4f6f8; border-bottom: 2px solid #000000; font-size: 0.75rem; }
.aura-table tr:hover { background-color: #fcfcfc; }
.fw-bold { font-weight: 700; text-transform: uppercase; }

.inline-input { border: 2px solid #a0a0a0 !important; padding: 8px 10px !important; font-family: 'Inter', sans-serif; font-size: 0.9rem !important; font-weight: 700 !important; color: #000000 !important; background: #ffffff !important; outline: none; transition: all 0.3s; }
.inline-input:focus { border-color: #000000 !important; box-shadow: 0 4px 10px rgba(0,0,0,0.1) !important; }
.stock-input { width: 80px !important; text-align: center !important; }
.price-input { width: 100px !important; text-align: right !important; }
.barcode-text { font-family: monospace; letter-spacing: 0.5px; font-weight: 600; font-size: 0.75rem; background: #f4f6f8; padding: 4px 6px;}

.action-buttons { display: flex; gap: 8px; align-items: center; }
.action-btn { background: transparent; border: 2px solid #000000; color: #000000; padding: 8px 12px; font-size: 0.7rem; font-weight: 700; letter-spacing: 1px; cursor: pointer; transition: all 0.3s; }
.action-btn:hover { background: #000000; color: #ffffff; }
.print-btn { background: #000000; color: #ffffff; }
.print-btn:hover { background: #333333; border-color: #333333; }
.delete-btn { color: #d93025; border-color: #d93025; }
.delete-btn:hover { background: #d93025; color: #ffffff; border-color: #d93025; }
.empty-state { text-align: center; padding: 40px; color: #888888; letter-spacing: 1px; }

.pagination-container { display: flex; justify-content: space-between; align-items: center; margin-top: 20px; font-size: 0.85rem; font-weight: 500; }
.pagination-info { color: #555; }
.pagination-buttons { display: flex; align-items: center; gap: 15px; }
.page-numbers { font-weight: 700; letter-spacing: 1px; color: #000; }
.page-btn { background: transparent; border: 2px solid #000; padding: 8px 15px; cursor: pointer; font-size: 0.75rem; font-weight: 700; letter-spacing: 1px; color: #000; transition: 0.3s; }
.page-btn:hover:not(:disabled) { background: #000; color: #fff; }
.page-btn:disabled { border-color: #ccc; color: #ccc; cursor: not-allowed; }

.modal-overlay { position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; background: rgba(0,0,0,0.7); display: flex; justify-content: center; align-items: center; z-index: 9999; backdrop-filter: blur(3px); margin: 0; padding: 0; }
.modal-content { background: #ffffff; padding: 40px; width: 400px; border: 2px solid #000; text-align: center; box-shadow: 0 15px 40px rgba(0,0,0,0.3); }
</style>