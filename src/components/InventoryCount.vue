<template>
  <div class="count-container">
    <div class="header-row">
      <h2 class="section-title">ENVANTER SAYIM YÖNETİMİ</h2>
      <div class="tab-buttons">
        <button :class="{'active-tab': viewTab === 'count'}" @click="viewTab = 'count'">YENİ SAYIM BAŞLAT</button>
        <button :class="{'active-tab': viewTab === 'history'}" @click="fetchHistory(); viewTab = 'history'">GEÇMİŞ SAYIM ARŞİVİ</button>
      </div>
    </div>

    <div v-if="viewTab === 'count'">
      
      <div class="controls-card">
        <div v-if="!isCounting && scannedList.length === 0" class="start-state">
          <p>Barkod okuyucuyu bağlayın ve sayımı başlatmak için butona tıklayın.</p>
          <button class="black-btn start-btn" @click="startCount">SAYIMI BAŞLAT</button>
        </div>

        <div v-else class="active-state">
          <div class="status-indicator" :class="{'paused': isPaused, 'active': !isPaused}">
            {{ isPaused ? '⏸ SAYIM DURAKLATILDI (Beklemede)' : '🟢 BARKOD OKUYUCU AKTİF (Okutmaya Devam Edin)' }}
          </div>
          
          <div class="action-buttons">
            <button v-if="!isPaused" class="action-btn pause-btn" @click="isPaused = true">DURDUR (MOLA)</button>
            <button v-if="isPaused" class="action-btn resume-btn" @click="isPaused = false">KALDIĞIM YERDEN DEVAM ET</button>
            <button class="action-btn finish-btn" @click="finishCount">SAYIMI BİTİR VE STOKLARI GÜNCELLE</button>
          </div>
        </div>
      </div>

      <div v-if="toastMsg" class="toast-alert">{{ toastMsg }}</div>

      <div class="table-wrapper" v-if="isCounting || scannedList.length > 0">
        <h3 style="margin-bottom: 15px; font-size: 0.85rem;">OKUTULAN ÜRÜNLER ({{ scannedList.length }} Çeşit)</h3>
        <table class="aura-table">
          <thead>
            <tr>
              <th>Barkod</th>
              <th>Ürün Adı</th>
              <th>Beden</th>
              <th style="text-align: center;">Sistemdeki Stok</th>
              <th style="text-align: center; color: green;">Sayılan (Okutulan)</th>
              <th style="text-align: center; color: red;">Fark (Kayıp/Fazla)</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="item in scannedList" :key="item.barcode">
              <td class="barcode-text">{{ item.barcode }}</td>
              <td><strong>{{ item.name }}</strong></td>
              <td>{{ item.size }}</td>
              <td style="text-align: center;">{{ item.expected }}</td>
              <td style="text-align: center; font-size: 1.1rem; font-weight: bold; color: green;">{{ item.counted }}</td>
              <td style="text-align: center; font-weight: bold;" :class="{'negative': item.variance < 0, 'positive': item.variance > 0}">
                {{ item.variance > 0 ? '+' : '' }}{{ item.variance }}
              </td>
            </tr>
            <tr v-if="scannedList.length === 0">
              <td colspan="6" class="empty-state">Henüz hiçbir ürün okutulmadı.</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <div v-if="viewTab === 'history'">
      <div v-if="!selectedHistoryId" class="table-wrapper">
        <table class="aura-table">
          <thead>
            <tr>
              <th>Sayım Numarası</th>
              <th>Tarih ve Saat</th>
              <th>Toplam Stok Farkı</th>
              <th>Durum</th>
              <th>İşlem</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="h in historyList" :key="h.id">
              <td>#SYM-{{ h.id }}</td>
              <td>{{ formatDate(h.created_at) }}</td>
              <td :class="{'negative': h.total_variance < 0}">{{ h.total_variance }} Adet</td>
              <td><span class="status-badge">{{ h.status }}</span></td>
              <td><button class="black-btn" style="padding: 6px 12px; font-size: 0.7rem;" @click="viewHistoryDetails(h.id)">DETAYLARI GÖR</button></td>
            </tr>
          </tbody>
        </table>
      </div>

      <div v-else class="history-detail-view">
        <button class="back-btn" @click="selectedHistoryId = null">⬅ Geri Dön</button>
        <h3 style="margin: 20px 0;">SAYIM DETAYI (#SYM-{{ selectedHistoryId }})</h3>
        <table class="aura-table">
          <thead>
            <tr>
              <th>Barkod</th>
              <th>Ürün Adı</th>
              <th>Sistemde Olan</th>
              <th>Sayılan</th>
              <th>Fark</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="item in historyDetails" :key="item.id">
              <td>{{ item.barcode }}</td>
              <td>{{ item.name }} ({{ item.size }})</td>
              <td>{{ item.expected_qty }}</td>
              <td>{{ item.counted_qty }}</td>
              <td :class="{'negative': item.variance < 0}">{{ item.variance }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted } from 'vue';

const viewTab = ref('count');

// Sayım Değişkenleri
const systemInventory = ref([]);
const scannedList = ref([]);
const isCounting = ref(false);
const isPaused = ref(false);

const lastScannedTimes = ref({}); // 3 saniye kuralı için hafıza
const toastMsg = ref('');

// Geçmiş Arşiv Değişkenleri
const historyList = ref([]);
const selectedHistoryId = ref(null);
const historyDetails = ref([]);

// 1. Sistemdeki tüm envanteri hafızaya al
const fetchInventory = async () => {
  try {
    const res = await fetch('/api/inventory');
    systemInventory.value = await res.json();
  } catch (err) { console.error("Envanter çekilemedi", err); }
};

// 2. Barkod Okuyucu Dinleyicisi (Klavye Taklidi)
let barcodeBuffer = '';
let scanTimeout = null;

const handleKeydown = (e) => {
  if (!isCounting.value || isPaused.value) return;
  // Eğer kullanıcı başka bir yere yazı yazıyorsa engelle
  if (e.target.tagName === 'INPUT' || e.target.tagName === 'TEXTAREA') return;

  if (e.key === 'Enter') {
    processBarcode(barcodeBuffer);
    barcodeBuffer = '';
  } else {
    // Sadece tek karakterleri al (Shift vs alma)
    if (e.key.length === 1) barcodeBuffer += e.key;
    
    clearTimeout(scanTimeout);
    scanTimeout = setTimeout(() => { barcodeBuffer = ''; }, 200); // 200ms içinde bitmezse sıfırla
  }
};

onMounted(() => {
  window.addEventListener('keydown', handleKeydown);
});

onUnmounted(() => {
  window.removeEventListener('keydown', handleKeydown);
});

// 3. Barkodu İşle ve 3 Saniye Korumasını Uygula
const processBarcode = (bc) => {
  if (!bc) return;

  const now = Date.now();
  // KORUMA: Aynı barkod 3 saniyeden (3000ms) önce tekrar okutulmuş mu?
  if (lastScannedTimes.value[bc] && (now - lastScannedTimes.value[bc] < 3000)) {
    toastMsg.value = `DİKKAT: ${bc} barkodu az önce okutuldu. Çift okuma engellendi!`;
    setTimeout(() => toastMsg.value = '', 2500);
    return;
  }
  
  // Hafızayı güncelle
  lastScannedTimes.value[bc] = now;

  // Sistemde var mı kontrol et
  const product = systemInventory.value.find(p => p.barcode === bc);
  if (!product) {
    toastMsg.value = `HATA: ${bc} barkodlu ürün sistemde bulunamadı!`;
    setTimeout(() => toastMsg.value = '', 2500);
    return;
  }

  // Listeye Ekle veya Miktarı Artır
  const existing = scannedList.value.find(s => s.barcode === bc);
  if (existing) {
    existing.counted++;
    existing.variance = existing.counted - existing.expected;
  } else {
    scannedList.value.push({
      barcode: bc,
      name: product.name,
      size: product.size,
      expected: product.stock,
      counted: 1,
      variance: 1 - product.stock
    });
  }
};

const startCount = async () => {
  await fetchInventory(); // En güncel stoğu al
  scannedList.value = [];
  lastScannedTimes.value = {};
  isCounting.value = true;
  isPaused.value = false;
};

const finishCount = async () => {
  if (scannedList.value.length === 0) return alert("Hiçbir ürün okutmadınız!");
  
  if (!confirm("Sayımı bitirip okuttuğunuz ürünlerin stoğunu güncellemek istiyor musunuz? (Okutulmayan ürünlerin stoğu değişmez)")) return;

  try {
    const res = await fetch('/api/inventory/count', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ items: scannedList.value })
    });
    
    if (await res.json()) {
      alert("Envanter başarıyla güncellendi ve arşive kaydedildi!");
      isCounting.value = false;
      scannedList.value = [];
    }
  } catch (err) { alert("Kaydedilirken hata oluştu!"); }
};

// --- GEÇMİŞ SAYIM KODLARI ---
const fetchHistory = async () => {
  selectedHistoryId.value = null;
  const res = await fetch('/api/inventory/counts');
  historyList.value = await res.json();
};

const viewHistoryDetails = async (id) => {
  const res = await fetch(`/api/inventory/counts/${id}`);
  historyDetails.value = await res.json();
  selectedHistoryId.value = id;
};

const formatDate = (dateStr) => {
  const d = new Date(dateStr);
  return d.toLocaleDateString('tr-TR') + ' ' + d.toLocaleTimeString('tr-TR', {hour: '2-digit', minute:'2-digit'});
};

</script>

<style scoped>
.count-container { width: 100%; padding-bottom: 50px; }
.header-row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 30px; border-bottom: 2px solid #000; padding-bottom: 15px; }
.section-title { font-family: 'Playfair Display', serif; font-size: 1.4rem; color: #000; font-weight: 700; margin: 0; }

.tab-buttons { display: flex; gap: 10px; }
.tab-buttons button { background: transparent; border: 2px solid #000; padding: 10px 20px; font-weight: 700; cursor: pointer; transition: 0.3s; }
.active-tab { background: #000 !important; color: #fff !important; }

.controls-card { background: #fff; border: 1px solid #e0e0e0; padding: 30px; margin-bottom: 20px; text-align: center; }
.start-state p { font-size: 1rem; color: #555; margin-bottom: 20px; font-weight: 600; }
.start-btn { padding: 15px 40px !important; font-size: 1rem !important; letter-spacing: 2px; }

.status-indicator { font-size: 1.2rem; font-weight: 800; margin-bottom: 25px; padding: 15px; border: 2px dashed #000; }
.active { background: #e6f4ea; color: #1e8e3e; border-color: #1e8e3e; }
.paused { background: #fef7e0; color: #f29900; border-color: #f29900; }

.action-buttons { display: flex; justify-content: center; gap: 15px; }
.action-btn { font-weight: 700; padding: 12px 25px; border: none; cursor: pointer; color: #fff; letter-spacing: 1px;}
.pause-btn { background: #f29900; }
.resume-btn { background: #1e8e3e; }
.finish-btn { background: #000; }

.toast-alert { background: #d93025; color: #fff; padding: 15px; text-align: center; font-weight: 700; margin-bottom: 20px; font-size: 1rem; letter-spacing: 1px;}

.table-wrapper { width: 100%; border: 1px solid #000; background: #fff; }
.aura-table { width: 100%; border-collapse: collapse; text-align: left; }
.aura-table th, .aura-table td { padding: 12px 15px; border-bottom: 1px solid #eee; font-size: 0.85rem; }
.aura-table th { font-weight: 700; text-transform: uppercase; background-color: #f4f6f8; border-bottom: 2px solid #000; }
.barcode-text { font-family: monospace; font-weight: 600; background: #f4f6f8; padding: 4px; }
.negative { color: #d93025 !important; }
.positive { color: #1e8e3e !important; }
.empty-state { text-align: center; padding: 40px; color: #888; }
.status-badge { background: #000; color: #fff; padding: 4px 8px; font-size: 0.7rem; font-weight: 700;}

.back-btn { background: none; border: none; font-weight: 800; font-size: 1rem; cursor: pointer; color: #555; text-decoration: underline; margin-bottom: 20px;}
</style>