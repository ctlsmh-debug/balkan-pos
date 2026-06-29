<template>
  <div class="accounting-container">
    
    <div class="financial-summary-grid">
      <div class="summary-card cash-card">
        <span class="card-title">💰 TAHMİNİ MEVCUT KASA</span>
        <span class="card-value">{{ formatCurrency(totals.currentCash) }}</span>
        <span class="card-desc">Satışlar, Giderler ve Ödemeler Dengesi</span>
      </div>
      <div class="summary-card receivable-card">
        <span class="card-title">👤 ECE ALACAK</span>
        <span class="card-value" :class="{ 'has-value': totals.eceReceivable > 0 }">
          {{ formatCurrency(totals.eceReceivable) }}
        </span>
        <span class="card-desc">Cebinden Harcanan - Alınan Ödeme</span>
      </div>
      <div class="summary-card receivable-card">
        <span class="card-title">👤 FATMANUR ALACAK</span>
        <span class="card-value" :class="{ 'has-value': totals.fatmanurReceivable > 0 }">
          {{ formatCurrency(totals.fatmanurReceivable) }}
        </span>
        <span class="card-desc">Cebinden Harcanan - Alınan Ödeme</span>
      </div>
    </div>

    <div class="accounting-entry-grid">
      
      <div class="entry-card expense-theme">
        <h3>1. GİDER İŞLEME</h3>
        <div class="form-wrapper">
          <label class="field-label">İşlem Tarihi:</label>
          <input type="date" v-model="expenseForm.date" class="text-input" />

          <label class="field-label">Ödeyen / Kaynak:</label>
          <select v-model="expenseForm.person" class="select-input">
            <option value="Kasa">Kasa (Doğrudan Kasadan Düşer)</option>
            <option value="Ece">Ece</option>
            <option value="Fatmanur">Fatmanur</option>
          </select>

          <label class="field-label">Açıklama:</label>
          <input type="text" v-model="expenseForm.description" placeholder="Gider detayı..." class="text-input" />

          <label class="field-label">Tutar (₺):</label>
          <div class="row">
            <input v-model.number="expenseForm.amount" type="number" placeholder="0.00" class="text-input font-bold" />
            <button class="black-btn" @click="saveExpense">GİDERİ İŞLE</button>
          </div>
        </div>
      </div>

      <div class="entry-card payment-theme">
        <h3>2. ÖDEME İŞLEME</h3>
        <div class="form-wrapper">
          <label class="field-label">İşlem Tarihi:</label>
          <input type="date" v-model="paymentForm.date" class="text-input" />

          <label class="field-label">Ödeme Yapılan Kişi:</label>
          <select v-model="paymentForm.person" class="select-input">
            <option value="Ece">Ece (Kasadan Eksilir)</option>
            <option value="Fatmanur">Fatmanur (Kasadan Eksilir)</option>
            <option value="Kasa">Kasa (Dışarıdan Kasaya Giriş)</option>
          </select>

          <label class="field-label">Açıklama:</label>
          <input type="text" v-model="paymentForm.description" placeholder="Ödeme detayı..." class="text-input" />

          <label class="field-label">Tutar (₺):</label>
          <div class="row">
            <input v-model.number="paymentForm.amount" type="number" placeholder="0.00" class="text-input font-bold" />
            <button class="black-btn" @click="savePayment">ÖDEMEYİ İŞLE</button>
          </div>
        </div>
      </div>

    </div>

    <div class="archive-section">
      <h2 class="archive-title">AYLIK MUHASEBE VE KASA HAREKETLERİ</h2>
      
      <div v-for="(data, month) in groupedData" :key="month" class="accordion-item">
        <div class="accordion-header" @click="toggleMonth(month)" :class="{'active-header': expandedMonths.includes(month)}">
          <span class="month-label">📂 {{ formatMonthLabel(month) }}</span>
          <div class="header-summary">
            <span>Kasa Akışı: <strong>{{ formatCurrency(data.monthCashFlow) }}</strong></span>
            <span class="accordion-icon">{{ expandedMonths.includes(month) ? '▲' : '▼' }}</span>
          </div>
        </div>

        <div v-if="expandedMonths.includes(month)" class="accordion-content">
          <div class="tables-grid">
            
            <div class="table-box">
              <h4>📉 İŞLENEN GIDERLER</h4>
              <table class="acc-table" v-if="data.expenses.length > 0">
                <tr v-for="item in data.expenses" :key="item.id">
                  <td>
                    <span class="date-tag">{{ formatDate(item.date) }}</span> 
                    <strong>{{ item.person }}</strong> 
                    <div class="sub-text" v-if="item.description">{{ item.description }}</div>
                  </td>
                  <td class="amt negative-text">-{{ item.amount }} ₺</td>
                  <td><button class="del-btn" @click="deleteItem('expenses', item.id)">✕</button></td>
                </tr>
              </table>
              <p class="empty-text" v-else>Bu ay gider kaydı bulunmuyor.</p>
            </div>

            <div class="table-box">
              <h4>💸 YAPILAN ÖDEMELER / GİRİŞLER</h4>
              <table class="acc-table" v-if="data.payments.length > 0">
                <tr v-for="item in data.payments" :key="item.id">
                  <td>
                    <span class="date-tag">{{ formatDate(item.date) }}</span> 
                    <strong>{{ item.person }}</strong>
                    <div class="sub-text" v-if="item.description">{{ item.description }}</div>
                  </td>
                  <td class="amt" :class="item.person === 'Kasa' ? 'positive-text' : 'negative-text'">
                    {{ item.person === 'Kasa' ? '+' : '-' }}{{ item.amount }} ₺
                  </td>
                  <td><button class="del-btn" @click="deleteItem('payments', item.id)">✕</button></td>
                </tr>
              </table>
              <p class="empty-text" v-else>Bu ay ödeme kaydı bulunmuyor.</p>
            </div>

            <div class="table-box">
              <h4>🏛️ KASA VE SATIŞ ÖZETİ</h4>
              <div class="kasa-summary-box">
                <div class="summary-line">
                  <span>Nakit Satışlar (+%100):</span>
                  <span class="positive-text">+{{ formatCurrency(data.salesSummary.nakit) }}</span>
                </div>
                <div class="summary-line">
                  <span>Kredi Kartı (+%96):</span>
                  <span class="positive-text">+{{ formatCurrency(data.salesSummary.kart) }}</span>
                </div>
                <div class="summary-line">
                  <span>Taksitli Satışlar (Ana Tutar):</span>
                  <span class="positive-text">+{{ formatCurrency(data.salesSummary.taksit) }}</span>
                </div>
                <hr style="margin: 10px 0; border: none; border-top: 1px solid #ddd;" />
                <div class="summary-line font-bold">
                  <span>Toplam Aylık Gelir:</span>
                  <span class="positive-text">{{ formatCurrency(data.monthSalesIncome) }}</span>
                </div>
              </div>
            </div>

          </div>
        </div>
      </div>
    </div>

  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue';

const rawExpenses = ref([]);
const rawPayments = ref([]);
const rawSales = ref([]);
const expandedMonths = ref([]);

// Formlar (Tarih varsayılan bugün gelir)
const expenseForm = ref({ date: new Date().toISOString().split('T')[0], person: 'Kasa', amount: null, description: '' });
const paymentForm = ref({ date: new Date().toISOString().split('T')[0], person: 'Ece', amount: null, description: '' });

// TÜM KÜMÜLATİF HESAPLAMALARI YAPAN MERKEZİ ALGORİTMA
const totals = computed(() => {
  let currentCash = 0;
  
  // 1. Sipariş Gelirlerini Hesapla (Komisyon kuralları)
  rawSales.value.forEach(sale => {
    const method = sale.payment_method ? sale.payment_method.toLowerCase() : '';
    if (method.includes('nakit')) {
      currentCash += sale.total_price;
    } else if (method.includes('taksit')) {
      currentCash += sale.total_price; // Taksitli satışlarda ana tutar komisyonsuz girer
    } else if (method.includes('kredi kartı') || method.includes('kart')) {
      currentCash += sale.total_price * 0.96; // Tek çekim kartta %4 kesinti
    } else {
      currentCash += sale.total_price; // Diğer durumlarda koruma amaçlı düz ekle
    }
  });

  // 2. Harcamaları Ayrıştır
  let eceExpenses = 0;
  let fatmanurExpenses = 0;

  rawExpenses.value.forEach(exp => {
    if (exp.person === 'Kasa') {
      currentCash -= exp.amount; // Kasadan harcandıysa direkt nakit eksilir
    } else if (exp.person === 'Ece') {
      eceExpenses += exp.amount;
    } else if (exp.person === 'Fatmanur') {
      fatmanurExpenses += exp.amount;
    }
  });

  // 3. Ödemeleri Ayrıştır
  let ecePayments = 0;
  let fatmanurPayments = 0;

  rawPayments.value.forEach(pay => {
    if (pay.person === 'Ece') {
      ecePayments += pay.amount;
      currentCash -= pay.amount; // Ece'ye ödeme yapıldıysa kasadan çıkar
    } else if (pay.person === 'Fatmanur') {
      fatmanurPayments += pay.amount;
      currentCash -= pay.amount; // Fatmanur'a ödeme yapıldıysa kasadan çıkar
    } else if (pay.person === 'Kasa') {
      currentCash += pay.amount; // Dışarıdan kasaya enjeksiyon yapıldıysa kasaya girer
    }
  });

  // 4. Net Alacak Hesaplama Formülü
  let eceNet = eceExpenses - ecePayments;
  let fatmanurNet = fatmanurExpenses - fatmanurPayments;

  let eceReceivable = 0;
  let fatmanurReceivable = 0;

  if (eceNet > fatmanurNet) {
    eceReceivable = eceNet - fatmanurNet;
  } else if (fatmanurNet > eceNet) {
    fatmanurReceivable = fatmanurNet - eceNet;
  }

  return { currentCash, eceReceivable, fatmanurReceivable };
});

// AY - YIL TABANLI MATRİS GRUPLAMASI
const groupedData = computed(() => {
  const groups = {};

  const getOrCreateGroup = (monthStr) => {
    if (!groups[monthStr]) {
      groups[monthStr] = {
        expenses: [], payments: [], sales: [],
        salesSummary: { nakit: 0, kart: 0, taksit: 0 },
        monthSalesIncome: 0, monthCashFlow: 0
      };
    }
    return groups[monthStr];
  };

  rawExpenses.value.forEach(item => getOrCreateGroup(item.date.slice(0, 7)).expenses.push(item));
  rawPayments.value.forEach(item => getOrCreateGroup(item.date.slice(0, 7)).payments.push(item));
  
  rawSales.value.forEach(sale => {
    if (!sale.date) return;
    const mStr = sale.date.slice(0, 7);
    const g = getOrCreateGroup(mStr);
    g.sales.push(sale);

    const method = sale.payment_method ? sale.payment_method.toLowerCase() : '';
    let calculatedIncome = sale.total_price;

    if (method.includes('nakit')) {
      g.salesSummary.nakit += sale.total_price;
    } else if (method.includes('taksit')) {
      g.salesSummary.taksit += sale.total_price;
    } else {
      g.salesSummary.kart += sale.total_price;
      calculatedIncome = sale.total_price * 0.96;
    }
    g.monthSalesIncome += calculatedIncome;
  });

  // Her ayın kendi net nakit akışını hesapla (Gelirler - Kasadan Çıkanlar)
  Object.keys(groups).forEach(m => {
    let flow = groups[m].monthSalesIncome;
    groups[m].expenses.forEach(e => { if (e.person === 'Kasa') flow -= e.amount; });
    groups[m].payments.forEach(p => { 
      if (p.person === 'Kasa') flow += p.amount;
      else flow -= p.amount;
    });
    groups[m].monthCashFlow = flow;
  });

  // Yeniden eskiye sırala
  return Object.keys(groups).sort().reverse().reduce((obj, key) => {
    obj[key] = groups[key]; return obj;
  }, {});
});

const toggleMonth = (month) => {
  if (expandedMonths.value.includes(month)) expandedMonths.value = expandedMonths.value.filter(m => m !== month);
  else expandedMonths.value.push(month);
};

const formatMonthLabel = (monthStr) => {
  const [year, month] = monthStr.split('-');
  const months = ["OCAK", "ŞUBAT", "MART", "NİSAN", "MAYIS", "HAZİRAN", "TEMMUZ", "AĞUSTOS", "EYLÜL", "EKİM", "KASIM", "ARALIK"];
  return `${months[parseInt(month) - 1]} ${year}`;
};

const formatDate = (dateStr) => {
  const p = dateStr.split('-'); return `${p[2]}.${p[1]}`;
};

const formatCurrency = (val) => {
  return new Intl.NumberFormat('tr-TR', { style: 'currency', currency: 'TRY' }).format(val || 0);
};

const fetchAllData = async () => {
  const [eRes, pRes, sRes] = await Promise.all([
    fetch('/api/accounting/expenses'),
    fetch('/api/accounting/payments'),
    fetch('/api/sales')
  ]);
  rawExpenses.value = await eRes.json();
  rawPayments.value = await pRes.json();
  rawSales.value = await sRes.json();

  // En güncel ayı otomatik açık getir
  if (Object.keys(groupedData.value).length > 0 && expandedMonths.value.length === 0) {
    expandedMonths.value.push(Object.keys(groupedData.value)[0]);
  }
};

const saveExpense = async () => {
  if (!expenseForm.value.amount || expenseForm.value.amount <= 0) return alert("Lütfen geçerli bir tutar girin!");
  await fetch('/api/accounting/expenses', { method: 'POST', headers: {'Content-Type':'application/json'}, body: JSON.stringify(expenseForm.value) });
  expenseForm.value = { date: new Date().toISOString().split('T')[0], person: 'Kasa', amount: null, description: '' };
  fetchAllData();
};

const savePayment = async () => {
  if (!paymentForm.value.amount || paymentForm.value.amount <= 0) return alert("Lütfen geçerli bir tutar girin!");
  await fetch('/api/accounting/payments', { method: 'POST', headers: {'Content-Type':'application/json'}, body: JSON.stringify(paymentForm.value) });
  paymentForm.value = { date: new Date().toISOString().split('T')[0], person: 'Ece', amount: null, description: '' };
  fetchAllData();
};

const deleteItem = async (type, id) => {
  if (!confirm("Bu kaydı silmek istediğinize emin misiniz? Tüm hesaplar yeniden kurulacaktır.")) return;
  await fetch(`/api/accounting/${type}/${id}`, { method: 'DELETE' });
  fetchAllData();
};

onMounted(fetchAllData);
</script>

<style scoped>
.accounting-container { width: 100%; padding-bottom: 100px; }

/* KÜMÜLATİF ÖZET KARTLARI */
.financial-summary-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 20px; margin-bottom: 40px; }
.summary-card { background: #fff; border: 2px solid #000; padding: 25px; display: flex; flex-direction: column; justify-content: center; }
.cash-card { background: #f4f6f8; border-width: 3px; }
.card-title { font-size: 0.75rem; font-weight: 800; color: #555; letter-spacing: 1px; }
.card-value { font-size: 1.8rem; font-weight: 900; color: #000; margin: 10px 0; font-family: monospace; }
.receivable-card .card-value.has-value { color: #1e8e3e; }
.card-desc { font-size: 0.7rem; color: #888; font-weight: 600; }

.accounting-entry-grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 20px; margin-bottom: 50px; }
.entry-card { background: #fff; border: 2px solid #000; padding: 25px; }
.entry-card h3 { font-size: 0.9rem; font-weight: 800; margin-bottom: 20px; border-bottom: 2px solid #000; padding-bottom: 10px; }
.expense-theme { background: #fdfcfc; }
.payment-theme { background: #fcfdfc; }

.field-label { font-size: 0.7rem; font-weight: 800; text-transform: uppercase; margin-bottom: 4px; display: block; color: #333; }
.form-wrapper { display: flex; flex-direction: column; gap: 10px; }
.row { display: flex; gap: 10px; }
.font-bold { font-weight: 900 !important; font-size: 1.1rem !important; }

.text-input, .select-input { padding: 12px !important; border: 2px solid #a0a0a0 !important; font-weight: 700 !important; width: 100%; }
.black-btn { background: #000; color: #fff; border: none; padding: 12px 25px; font-weight: 700; cursor: pointer; min-width: 130px; }

/* AKORDEON ARŞİV */
.archive-section { margin-top: 50px; }
.archive-title { font-family: 'Playfair Display', serif; font-size: 1.4rem; margin-bottom: 25px; text-align: center; border-top: 2px solid #000; padding-top: 30px; }
.accordion-item { border: 2px solid #000; margin-bottom: 15px; background: #fff; }
.accordion-header { background: #f4f6f8; color: #000; padding: 18px 25px; cursor: pointer; display: flex; justify-content: space-between; align-items: center; }
.header-summary { display: flex; gap: 30px; align-items: center; font-size: 0.9rem; font-weight: 600; }
.month-label { font-size: 1.1rem; font-weight: 800; letter-spacing: 1px; }
.active-header { background: #000 !important; color: #fff !important; }
.accordion-content { padding: 30px; background: #fff; }

.tables-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 30px; }
.table-box h4 { font-size: 0.75rem; font-weight: 800; color: #000; margin-bottom: 15px; border-bottom: 2px solid #000; padding-bottom: 5px; text-transform: uppercase; letter-spacing: 1px; }
.acc-table { width: 100%; border-collapse: collapse; }
.acc-table td { padding: 10px 0; border-bottom: 1px solid #f0f0f0; font-size: 0.85rem; }
.amt { font-weight: 800; text-align: right; width: 110px; font-family: monospace; }
.negative-text { color: #d93025; }
.positive-text { color: #1e8e3e; }
.date-tag { background: #f4f6f8; border: 1px solid #ddd; font-size: 0.7rem; padding: 2px 4px; margin-right: 5px; font-weight: 700; }
.sub-text { color: #777; font-size: 0.75rem; margin-top: 2px; }
.del-btn { color: #d93025; background: none; border: none; font-weight: 900; cursor: pointer; padding-left: 15px; }
.empty-text { font-size: 0.8rem; color: #888; font-style: italic; padding: 15px 0; text-align: center; }

/* KASA ÖZET KUTUSU */
.kasa-summary-box { background: #fafafa; border: 1px solid #eee; padding: 15px; display: flex; flex-direction: column; gap: 10px; }
.summary-line { display: flex; justify-content: space-between; font-size: 0.8rem; font-weight: 600; }
</style>