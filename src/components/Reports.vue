<template>
  <div class="reports-container">
    
    <div class="dashboard-section">
      <div class="dashboard-header">
        <h2 class="section-title">SATIŞ VE CİRO ÖZETİ</h2>
        
        <div class="date-filters">
          <input type="date" v-model="startDate" class="date-input" />
          <span class="date-sep">-</span>
          <input type="date" v-model="endDate" class="date-input" />
          <button class="filter-btn" @click="fetchSalesSummary">FİLTRELE</button>
        </div>
      </div>

      <div class="summary-cards">
        <div class="card primary-card">
          <div class="card-title">SEÇİLİ TARİH CİROSU</div>
          <div class="card-total">{{ formatCurrency(salesReport.rangeTotal.revenue) }} ₺</div>
          <div class="card-stats">
            <div class="stat-row profit-row"><span>Tahmini Kâr:</span><span>{{ formatCurrency(calculateProfit(salesReport.rangeTotal)) }} ₺</span></div>
            <div class="stat-row margin-row"><span>Ortalama Kâr Marjı:</span><span>%{{ formatCurrency(calculateMargin(salesReport.rangeTotal)) }}</span></div>
          </div>
          <div class="card-details">
            <div v-for="detail in salesReport.rangeDetails" :key="detail.payment_method" class="detail-row">
              <span class="detail-label">{{ detail.payment_method }}:</span><span class="detail-val">{{ formatCurrency(detail.total) }} ₺</span>
            </div>
            <div v-if="salesReport.rangeDetails.length === 0" class="detail-row empty-detail">Belirtilen tarihte satış yok.</div>
          </div>
        </div>

        <div class="card secondary-card">
          <div class="card-title">SON 7 GÜN CİROSU</div>
          <div class="card-total">{{ formatCurrency(salesReport.weeklyTotal.revenue) }} ₺</div>
          <div class="card-stats">
            <div class="stat-row profit-row"><span>Tahmini Kâr:</span><span>{{ formatCurrency(calculateProfit(salesReport.weeklyTotal)) }} ₺</span></div>
            <div class="stat-row margin-row"><span>Ortalama Kâr Marjı:</span><span>%{{ formatCurrency(calculateMargin(salesReport.weeklyTotal)) }}</span></div>
          </div>
        </div>

        <div class="card secondary-card">
          <div class="card-title">BU AYKİ CİRO (Toplam)</div>
          <div class="card-total">{{ formatCurrency(salesReport.monthlyTotal.revenue) }} ₺</div>
          <div class="card-stats">
            <div class="stat-row profit-row"><span>Tahmini Kâr:</span><span>{{ formatCurrency(calculateProfit(salesReport.monthlyTotal)) }} ₺</span></div>
            <div class="stat-row margin-row"><span>Ortalama Kâr Marjı:</span><span>%{{ formatCurrency(calculateMargin(salesReport.monthlyTotal)) }}</span></div>
          </div>
        </div>
      </div>
    </div>

    <hr class="section-divider" />

    <div class="table-section">
      <h2 class="section-title">KAYNAK BAZLI MALİYET VE BEKLENEN CİRO</h2>
      <div class="table-wrapper">
        <table class="aura-table">
          <thead>
            <tr>
              <th>Ürün Kaynağı</th><th style="text-align: center;">Mevcut Stok</th><th style="text-align: right;">Toplam Maliyet (Alış)</th><th style="text-align: right;">Potansiyel Ciro (Satış)</th><th style="text-align: right;">Beklenen Kâr</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(item, index) in reportData" :key="index">
              <td class="fw-bold">{{ item.source }}</td>
              <td style="text-align: center;">{{ item.total_stock || 0 }} Adet</td>
              <td style="text-align: right;">{{ formatCurrency(item.total_cost) }} ₺</td>
              <td style="text-align: right; color: #28a745; font-weight: 700;">{{ formatCurrency(item.potential_revenue) }} ₺</td>
              <td style="text-align: right; font-weight: 800;">{{ formatCurrency(item.potential_revenue - item.total_cost) }} ₺</td>
            </tr>
            <tr v-if="reportData.length === 0"><td colspan="5" class="empty-state">RAPORLANACAK VERİ BULUNAMADI.</td></tr>
          </tbody>
          <tfoot v-if="reportData.length > 0">
            <tr class="grand-total-row">
              <td>GENEL TOPLAM</td>
              <td style="text-align: center;">{{ grandTotalStock }} Adet</td>
              <td style="text-align: right;">{{ formatCurrency(grandTotalCost) }} ₺</td>
              <td style="text-align: right; color: #28a745;">{{ formatCurrency(grandTotalRevenue) }} ₺</td>
              <td style="text-align: right;">{{ formatCurrency(grandTotalRevenue - grandTotalCost) }} ₺</td>
            </tr>
          </tfoot>
        </table>
      </div>
    </div>

    <hr class="section-divider" />

    <div class="trends-container">
      
      <div class="trend-box best-sellers-box">
        <h2 class="section-title" style="font-size: 1rem; margin-bottom: 15px;">EN ÇOK SATAN ÜRÜNLER (SON 7 GÜN)</h2>
        <div class="table-wrapper" style="margin-top: 0;">
          <table class="aura-table small-table">
            <thead>
              <tr><th>Sıra</th><th>Ürün Adı</th><th>Beden</th><th style="text-align: center;">Adet</th></tr>
            </thead>
            <tbody>
              <tr v-for="(item, index) in bestSellers" :key="index">
                <td style="font-weight: 800; color: #555;">#{{ index + 1 }}</td>
                <td class="fw-bold">{{ item.name }}</td>
                <td>{{ item.size }}</td>
                <td style="text-align: center; font-weight: 800; color: #28a745;">{{ item.total_qty }}</td>
              </tr>
              <tr v-if="bestSellers.length === 0"><td colspan="4" class="empty-state">Satış yok.</td></tr>
            </tbody>
          </table>
        </div>
      </div>

      <div class="trend-box pie-chart-box">
        <h2 class="section-title" style="font-size: 1rem; margin-bottom: 15px;">KATEGORİ DAĞILIMI (SON 7 GÜN)</h2>
        
        <div v-if="categoryBestSellers.length > 0" class="pie-chart-wrapper">
          <div class="pie-chart" :style="pieChartStyle"></div>
          
          <div class="pie-legend">
            <div v-for="(cat, index) in categoryBestSellers" :key="index" class="legend-item">
              <span class="legend-color" :style="{ backgroundColor: pieColors[index] }"></span>
              <span class="legend-text"><strong>{{ cat.category }}</strong> ({{ cat.total_qty }} Adet)</span>
            </div>
          </div>
        </div>
        
        <div v-else class="empty-state" style="margin-top: 40px;">Veri bulunmuyor.</div>
      </div>

    </div>

  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue';

const formatCurrency = (value) => {
  if (!value) return '0,00';
  return new Intl.NumberFormat('tr-TR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(value);
};

const today = new Date().toISOString().split('T')[0];
const startDate = ref(today);
const endDate = ref(today);

const salesReport = ref({ 
  rangeDetails: [], rangeTotal: { revenue: 0, cost: 0 },
  weeklyTotal: { revenue: 0, cost: 0 }, monthlyTotal: { revenue: 0, cost: 0 } 
});

const reportData = ref([]);
const bestSellers = ref([]); 
const categoryBestSellers = ref([]); 

// Pie Chart Renkleri (Siyah/Gri/Mavi Monokrom veya şık tonlar)
const pieColors = ['#000000', '#555555', '#888888', '#bbbbbb', '#e0e0e0'];

const calculateProfit = (data) => { if (!data) return 0; return (data.revenue || 0) - (data.cost || 0); };
const calculateMargin = (data) => {
  if (!data || !data.revenue || data.revenue === 0) return 0;
  return (((data.revenue || 0) - (data.cost || 0)) / data.revenue) * 100;
};

const fetchSalesSummary = async () => {
  try {
    const response = await fetch(`/api/reports/sales-summary?startDate=${startDate.value}&endDate=${endDate.value}`);
    salesReport.value = await response.json();
  } catch (error) { console.error("Satış özeti çekilemedi:", error); }
};

const fetchReport = async () => {
  try {
    const response = await fetch('/api/reports/source-summary');
    reportData.value = await response.json();
  } catch (error) { console.error("Maliyet raporu çekilemedi:", error); }
};

const fetchBestSellers = async () => {
  try {
    const resProducts = await fetch('/api/reports/best-sellers');
    bestSellers.value = await resProducts.json();

    const resCategories = await fetch('/api/reports/category-best-sellers');
    categoryBestSellers.value = await resCategories.json();
  } catch (error) { console.error("Trendler çekilemedi:", error); }
};

const pieChartStyle = computed(() => {
  if (categoryBestSellers.value.length === 0) return '';
  const total = categoryBestSellers.value.reduce((sum, cat) => sum + cat.total_qty, 0);
  let currentAngle = 0;
  
  const gradients = categoryBestSellers.value.map((cat, i) => {
    const angle = (cat.total_qty / total) * 360;
    const segment = `${pieColors[i]} ${currentAngle}deg ${currentAngle + angle}deg`;
    currentAngle += angle;
    return segment;
  });

  return `background: conic-gradient(${gradients.join(', ')})`;
});

const grandTotalStock = computed(() => reportData.value.reduce((sum, item) => sum + (item.total_stock || 0), 0));
const grandTotalCost = computed(() => reportData.value.reduce((sum, item) => sum + (item.total_cost || 0), 0));
const grandTotalRevenue = computed(() => reportData.value.reduce((sum, item) => sum + (item.potential_revenue || 0), 0));

onMounted(() => {
  fetchSalesSummary();
  fetchReport();
  fetchBestSellers();
});
</script>

<style scoped>
.reports-container { width: 100%; display: flex; flex-direction: column; gap: 40px; padding-bottom: 50px; }
.section-title { font-family: 'Playfair Display', serif; color: #000000; font-size: 1.2rem; margin: 0; text-transform: uppercase; letter-spacing: 1px; font-weight: 600; }
.section-divider { border: 0; height: 1px; background: #e0e0e0; margin: 0; }

.dashboard-header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 25px; }
.date-filters { display: flex; align-items: center; gap: 10px; background: #f4f6f8; padding: 10px 15px; border: 1px solid #ced4da; }
.date-input { padding: 8px 12px !important; border: 1px solid #ccc !important; font-size: 0.85rem !important; outline: none; }
.date-sep { font-weight: 800; color: #555; }
.filter-btn { background: #000; color: #fff; border: none; padding: 10px 20px; font-weight: 700; cursor: pointer; transition: 0.3s; letter-spacing: 1px; font-size: 0.8rem; }
.filter-btn:hover { background: #333; }

.summary-cards { display: flex; gap: 30px; }
.card { flex: 1; padding: 30px; background: #fff; border: 2px solid #ced4da; display: flex; flex-direction: column; justify-content: flex-start; }
.card-title { font-size: 0.85rem; font-weight: 700; color: #555; letter-spacing: 1px; margin-bottom: 15px; text-transform: uppercase; }
.card-total { font-size: 2.2rem; font-weight: 800; color: #000; margin-bottom: 20px; font-family: 'Playfair Display', serif;}

.primary-card { border-color: #000; box-shadow: 0 4px 15px rgba(0,0,0,0.05); }
.primary-card .card-title { color: #000; }
.card-stats { background: #f9f9f9; padding: 15px; border: 1px solid #eef2f5; margin-bottom: 20px; }
.stat-row { display: flex; justify-content: space-between; font-size: 0.9rem; font-weight: 700; margin-bottom: 8px; }
.stat-row:last-child { margin-bottom: 0; }
.profit-row { color: #28a745; }
.margin-row { color: #17a2b8; }
.card-details { border-top: 1px dashed #ccc; padding-top: 15px; }
.detail-row { display: flex; justify-content: space-between; font-size: 0.9rem; font-weight: 600; margin-bottom: 8px; color: #333; }
.empty-detail { color: #888; font-style: italic; font-weight: 500; }

.table-wrapper { width: 100%; overflow-x: auto; border: 1px solid #000000; margin-top: 20px; background: #ffffff; }
.aura-table { width: 100%; border-collapse: collapse; text-align: left; }
.aura-table th, .aura-table td { padding: 15px 20px; border-bottom: 1px solid #e0e0e0; font-size: 0.9rem; color: #000000; vertical-align: middle; }
.aura-table th { font-weight: 700; text-transform: uppercase; letter-spacing: 1px; background-color: #f4f6f8; border-bottom: 2px solid #000000; font-size: 0.8rem; }
.aura-table tr:hover { background-color: #fcfcfc; }
.small-table th, .small-table td { padding: 10px 15px; font-size: 0.8rem; }

.fw-bold { font-weight: 700; text-transform: uppercase; }
.barcode-text { font-family: monospace; letter-spacing: 1px; color: #555; background: #f4f6f8; padding: 4px 8px; font-size: 0.75rem; }
.empty-state { text-align: center; padding: 40px; color: #888888; letter-spacing: 1px; font-style: italic; }
.grand-total-row td { background-color: #000000; color: #ffffff; font-weight: 800; letter-spacing: 1px; border-bottom: none; font-size: 1rem; }

/* TRENDLER VE PIE CHART TASARIMI */
.trends-container { display: flex; gap: 30px; align-items: stretch; }
.trend-box { flex: 1; border: 2px solid #000; padding: 25px; background: #fff; display: flex; flex-direction: column;}
.best-sellers-box { flex: 1.5; }

.pie-chart-wrapper { display: flex; flex-direction: column; align-items: center; justify-content: center; margin-top: 20px; flex-grow: 1; }
.pie-chart { width: 220px; height: 220px; border-radius: 50%; border: 3px solid #000; margin-bottom: 30px; box-shadow: 0 5px 15px rgba(0,0,0,0.1); }
.pie-legend { display: flex; flex-direction: column; gap: 10px; width: 100%; padding: 0 20px;}
.legend-item { display: flex; align-items: center; gap: 10px; font-size: 0.85rem; color: #333; }
.legend-color { width: 15px; height: 15px; border-radius: 3px; display: inline-block; border: 1px solid #000; }
.legend-text { flex: 1; display: flex; justify-content: space-between; border-bottom: 1px dashed #eee; padding-bottom: 3px;}
</style>