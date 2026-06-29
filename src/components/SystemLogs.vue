<template>
  <div class="logs-container">
    
    <div class="filter-bar">
      <input 
        v-model="searchQuery" 
        @keyup.enter="searchLogs"
        type="text" 
        placeholder="Barkod veya Ürün Adı yazıp Enter'a basın..." 
        class="search-input" 
      />
      <button @click="searchLogs" class="black-btn">ARA</button>
      <button @click="resetSearch" class="clear-btn" v-if="searchQuery">TEMİZLE</button>
    </div>

    <div class="table-wrapper">
      <table class="aura-table">
        <thead>
          <tr>
            <th>Tarih / Saat</th>
            <th>Ürün Bilgisi</th>
            <th>Barkod</th>
            <th style="text-align: center;">Eski Stok</th>
            <th style="text-align: center;">Yeni Stok</th>
            <th style="text-align: right;">Eski Fiyat</th>
            <th style="text-align: right;">Yeni Fiyat</th>
            <th style="text-align: center;">Durum</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="log in logs" :key="log.id">
            <td class="date-text">{{ formatDateTime(log.created_at) }}</td>
            <td class="fw-bold">{{ log.name }} ({{ log.size }}) <span v-if="log.color && log.color !== '-'">- {{ log.color }}</span></td>
            <td class="barcode-text">{{ log.barcode }}</td>
            <td style="text-align: center; color: #777;">{{ log.old_stock }} Adet</td>
            <td style="text-align: center; font-weight: 800;" :class="log.new_stock > log.old_stock ? 'pos-change' : 'neg-change'">
              {{ log.new_stock }} Adet
            </td>
            <td style="text-align: right; color: #777;">{{ log.old_price.toFixed(2) }} ₺</td>
            <td style="text-align: right; font-weight: 800;" :class="log.new_price > log.old_price ? 'pos-change' : 'neg-change'">
              {{ log.new_price.toFixed(2) }} ₺
            </td>
            <td style="text-align: center;">
              <span class="status-badge" :class="getBadgeClass(log)">
                {{ getStatusText(log) }}
              </span>
            </td>
          </tr>
          <tr v-if="logs.length === 0">
            <td colspan="8" class="empty-state">HİÇBİR STOK VEYA FİYAT DEĞİŞİKLİK LOGU BULUNAMADI.</td>
          </tr>
        </tbody>
      </table>
    </div>

    <div class="pagination" v-if="totalPages > 1">
      <button class="page-btn" :disabled="currentPage === 1" @click="changePage(currentPage - 1)">◀ Önceki</button>
      <span class="page-info">Sayfa <strong>{{ currentPage }}</strong> / {{ totalPages }} (Toplam {{ totalRecords }} Kayıt)</span>
      <button class="page-btn" :disabled="currentPage === totalPages" @click="changePage(currentPage + 1)">Sonraki ▶</button>
    </div>

  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue';

const logs = ref([]);
const currentPage = ref(1);
const totalPages = ref(1);
const totalRecords = ref(0);
const searchQuery = ref('');

const fetchLogs = async () => {
  try {
    const response = await fetch(`/api/system-logs?page=${currentPage.value}&search=${searchQuery.value}`);
    const data = await response.json();
    logs.value = data.logs;
    currentPage.value = data.currentPage;
    totalPages.value = data.totalPages;
    totalRecords.value = data.totalRecords;
  } catch (error) {
    console.error("Loglar çekilemedi:", error);
  }
};

const searchLogs = () => {
  currentPage.value = 1; // Aramada ilk sayfaya dön
  fetchLogs();
};

const resetSearch = () => {
  searchQuery.value = '';
  currentPage.value = 1;
  fetchLogs();
};

const changePage = (page) => {
  if (page < 1 || page > totalPages.value) return;
  currentPage.value = page;
  fetchLogs();
};

const formatDateTime = (dateStr) => {
  // SQLite formatını (YYYY-MM-DD HH:MM:SS) yerel saate çevirir
  const d = new Date(dateStr);
  return d.toLocaleString('tr-TR', { day:'2-digit', month:'2-digit', year:'numeric', hour:'2-digit', minute:'2-digit' });
};

const getStatusText = (log) => {
  const stockChanged = log.old_stock !== log.new_stock;
  const priceChanged = log.old_price !== log.new_price;
  if(stockChanged && priceChanged) return "Stok + Fiyat";
  if(stockChanged) return log.new_stock > log.old_stock ? "Stok Artış" : "Stok Azalış";
  if(priceChanged) return log.new_price > log.old_price ? "Zam" : "İndirim";
  return "Güncelleme";
};

const getBadgeClass = (log) => {
  const text = getStatusText(log);
  if(text.includes("Artış") || text.includes("Zam")) return "badge-up";
  if(text.includes("Azalış") || text.includes("İndirim")) return "badge-down";
  return "badge-both";
};

onMounted(fetchLogs);
</script>

<style scoped>
.logs-container { width: 100%; display: flex; flex-direction: column; gap: 20px; padding-bottom: 50px; }

.filter-bar { display: flex; gap: 10px; background: #f4f6f8; padding: 15px; border: 1px solid #ced4da; align-items: center; }
.search-input { flex: 1; padding: 12px !important; font-size: 0.95rem !important; }
.black-btn { padding: 12px 25px; background: #000; color: #fff; border: none; font-weight: 700; cursor: pointer; }
.clear-btn { background: #fff; color: #000; border: 2px solid #000; padding: 10px 20px; font-weight: 700; cursor: pointer; }

.table-wrapper { border: 1px solid #000; background: #fff; overflow-x: auto; }
.aura-table { width: 100%; border-collapse: collapse; text-align: left; }
.aura-table th, .aura-table td { padding: 12px 20px; border-bottom: 1px solid #e0e0e0; font-size: 0.85rem; }
.aura-table th { background: #f4f6f8; font-weight: 700; text-transform: uppercase; border-bottom: 2px solid #000; font-size: 0.75rem; color: #555; }
.aura-table tr:hover { background: #fafafa; }

.fw-bold { font-weight: 700; text-transform: uppercase; color: #000; }
.barcode-text { font-family: monospace; background: #f4f6f8; padding: 3px 6px; font-size: 0.8rem; }
.date-text { color: #555; font-weight: 600; font-size: 0.8rem; }

.pos-change { color: #1e8e3e; }
.neg-change { color: #d93025; }
.empty-state { text-align: center; padding: 40px; color: #888; font-style: italic; }

/* DURUM ROZETLERİ */
.status-badge { padding: 4px 8px; font-size: 0.7rem; font-weight: 700; text-transform: uppercase; letter-spacing: 0.5px; }
.badge-up { background: #e8f5e9; color: #1e8e3e; border: 1px solid #1e8e3e; }
.badge-down { background: #ffe2e5; color: #d93025; border: 1px solid #d93025; }
.badge-both { background: #e3f2fd; color: #0d47a1; border: 1px solid #0d47a1; }

/* SAYFALAMA */
.pagination { display: flex; justify-content: center; align-items: center; gap: 20px; margin-top: 20px; padding: 15px; background: #f4f6f8; border: 1px solid #ced4da; }
.page-btn { background: #fff; border: 2px solid #000; padding: 8px 16px; font-weight: 700; cursor: pointer; transition: 0.2s; }
.page-btn:hover:not(:disabled) { background: #000; color: #fff; }
.page-btn:disabled { color: #ccc; border-color: #ccc; cursor: not-allowed; }
.page-info { font-size: 0.85rem; color: #333; }
</style>