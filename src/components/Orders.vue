<template>
  <div class="orders-container">
    <h2 class="section-title">SİPARİŞ YÖNETİMİ & İADE</h2>
    
    <div class="modal-overlay" v-if="message" @click.self="message = ''" style="z-index: 10001;">
      <div class="modal-content">
        <h2 style="font-family: 'Playfair Display', serif; margin-bottom: 20px;">BİLGİLENDİRME</h2>
        <p style="font-weight: 600; font-size: 1rem; margin-bottom: 30px; line-height: 1.5;">{{ message }}</p>
        <button @click="message = ''" class="black-btn">TAMAM</button>
      </div>
    </div>

    <div class="modal-overlay" v-if="confirmDialog.show" @click.self="confirmDialog.show = false" style="z-index: 10000;">
      <div class="modal-content">
        <h2 style="font-family: 'Playfair Display', serif; margin-bottom: 20px; color: #d93025;">ONAY GEREKİYOR</h2>
        <p style="font-weight: 600; font-size: 1rem; margin-bottom: 30px; line-height: 1.5;">{{ confirmDialog.text }}</p>
        <div style="display: flex; gap: 15px;">
          <button @click="confirmDialog.show = false" class="cancel-btn" style="flex: 1;">İPTAL</button>
          <button @click="executeConfirm" class="black-btn" style="flex: 1; margin: 0;">ONAYLA</button>
        </div>
      </div>
    </div>

    <div class="orders-list">
      <div v-for="(dayOrders, day) in groupedOrders" :key="day" class="day-accordion">
        
        <div class="day-header" @click="toggleDay(day)" :class="{'active-day': expandedDays.includes(day)}">
          <span class="day-title">📅 {{ formatDayToTurkish(day) }} </span>
          <div class="day-summary">
            <span>{{ dayOrders.length }} Sipariş</span>
            <span class="toggle-icon">{{ expandedDays.includes(day) ? '▲' : '▼' }}</span>
          </div>
        </div>

        <div v-if="expandedDays.includes(day)" class="day-content">
          <div v-for="order in dayOrders" :key="order.id" class="order-card">
            
            <div class="order-header" @click="toggleOrder(order.id)">
              <div class="order-info">
                <span class="order-id">SİPARİŞ #{{ order.id }}</span>
                <span class="order-date">{{ new Date(order.date).toLocaleTimeString('tr-TR', {hour: '2-digit', minute:'2-digit'}) }}</span>
              </div>
              <div class="order-summary-inline">
                <span class="payment-badge">{{ order.payment_method }}</span>
                <span v-if="order.discount_rate > 0" class="discount-badge">
                  %{{ Math.round((order.discount_rate / (order.total_price + order.discount_rate)) * 100) }} İndirim
                </span>
                <span class="order-total">{{ order.total_price.toFixed(2) }} ₺</span>
                <span class="toggle-icon" style="margin-left:15px;">{{ expandedOrderId === order.id ? '▲' : '▼' }}</span>
              </div>
            </div>

            <div class="order-details" v-if="expandedOrderId === order.id">
              <div class="details-action-bar">
                <button class="black-btn" style="padding: 10px 20px; width: auto;" @click="openExchangeModal(order)">
                  SİPARİŞİ DÜZENLE / DEĞİŞİM YAP
                </button>
              </div>

              <table class="aura-table">
                <thead>
                  <tr>
                    <th>Ürün</th>
                    <th>Barkod</th>
                    <th>Birim Fiyat</th>
                    <th>Adet</th>
                    <th>İşlem</th>
                  </tr>
                </thead>
                <tbody>
                  <tr v-for="item in order.items" :key="item.item_id">
                    <td class="fw-bold">{{ item.name }} <span v-if="item.color && item.color !== '-'">({{ item.color }})</span> ({{ item.size }})</td>
                    <td class="barcode-text">{{ item.barcode }}</td>
                    <td>{{ item.price.toFixed(2) }} ₺</td>
                    <td>{{ item.qty }}</td>
                    <td>
                      <button class="action-btn return-btn" @click="returnItem(order, item)">TEKİL İADE AL</button>
                    </td>
                  </tr>
                  <tr v-if="order.items.length === 0">
                    <td colspan="5" class="empty-state">Bu siparişte ürün bulunmuyor.</td>
                  </tr>
                </tbody>
              </table>
            </div>

          </div>
        </div>

      </div>
      
      <div v-if="Object.keys(groupedOrders).length === 0" style="text-align: center; padding: 40px; color: #888;">
        Henüz kayıtlı sipariş bulunmuyor.
      </div>
    </div>

    <div class="modal-overlay" v-if="exchangeModalOpen" @click.self="closeExchangeModal">
      <div class="exchange-modal-box">
        <div class="modal-header">
          <h2>SİPARİŞ DÜZENLEME (Sipariş #{{ currentExchangeOrder.id }})</h2>
          <button class="close-btn" @click="closeExchangeModal">✕</button>
        </div>
        <div class="scanner-section">
          <input 
            ref="exchangeBarcodeRef" v-model="exchangeBarcode" @keyup.enter="scanForExchange"
            type="text" class="scanner-input" placeholder="EKLENECEK YENİ ÜRÜNÜN BARKODUNU OKUTUN..." autofocus
          />
        </div>
        <div class="exchange-layout">
          <div class="cart-section">
            <h3 class="cart-title">MEVCUT SİPARİŞ (İade Edilecekleri Çıkarın)</h3>
            <div class="table-container mb-20">
              <table class="aura-table">
                <thead><tr><th>Ürün</th><th>Barkod</th><th>Adet</th><th>Fiyat</th><th></th></tr></thead>
                <tbody>
                  <tr v-for="(item, index) in oldExchangeItems" :key="index">
                    <td class="fw-bold">{{ item.name }} ({{ item.size }})</td>
                    <td class="barcode-text">{{ item.barcode }}</td>
                    <td><input type="number" v-model.number="item.qty" min="1" class="qty-input"></td>
                    <td>{{ (item.price || item.sale_price).toFixed(2) }} ₺</td>
                    <td><button class="remove-btn" @click="removeItemFromExchange(item)">✕</button></td>
                  </tr>
                </tbody>
              </table>
            </div>

            <h3 class="cart-title new-title">YENİ EKLENENLER (Değişim Yapılacaklar)</h3>
            <div class="table-container">
              <table class="aura-table">
                <thead><tr><th>Ürün</th><th>Barkod</th><th>Adet</th><th>Fiyat</th><th></th></tr></thead>
                <tbody>
                  <tr v-for="(item, index) in newExchangeItems" :key="index">
                    <td class="fw-bold" style="color: #28a745;">{{ item.name }} ({{ item.size }})</td>
                    <td class="barcode-text">{{ item.barcode }}</td>
                    <td><input type="number" v-model.number="item.qty" min="1" class="qty-input"></td>
                    <td>{{ (item.price || item.sale_price).toFixed(2) }} ₺</td>
                    <td><button class="remove-btn" @click="removeItemFromExchange(item)">✕</button></td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>

          <div class="summary-section">
            <div class="summary-box">
              <div class="summary-row"><span>Eski Sipariş Tutarı:</span><span>{{ oldOrderTotal.toFixed(2) }} ₺</span></div>
              <div class="summary-row"><span>Yeni Sipariş Tutarı:</span><span>{{ newOrderTotal.toFixed(2) }} ₺</span></div>
              <hr>
              <div class="summary-row diff-row" :class="{'positive': diffAmount > 0, 'negative': diffAmount < 0}">
                <span>{{ diffAmount > 0 ? 'ALINACAK FARK:' : diffAmount < 0 ? 'İADE EDİLECEK:' : 'FARK YOK' }}</span>
                <span>{{ Math.abs(diffAmount).toFixed(2) }} ₺</span>
              </div>
              <div class="payment-method-section" v-if="diffAmount !== 0">
                <p class="payment-title">{{ diffAmount > 0 ? 'Fark Nasıl Tahsil Edildi?' : 'İade Nasıl Yapıldı?' }}</p>
                <div class="payment-methods">
                  <button class="pay-btn" :class="{'selected': exchangePayment === 'Kredi Kartı'}" @click="exchangePayment = 'Kredi Kartı'">KREDİ KARTI</button>
                  <button class="pay-btn" :class="{'selected': exchangePayment === 'Nakit'}" @click="exchangePayment = 'Nakit'">NAKİT</button>
                </div>
              </div>
              <button class="black-btn" style="margin-top: 20px;" @click="requestConfirmExchange" :disabled="exchangeCart.length === 0 || (diffAmount !== 0 && !exchangePayment)">
                DEĞİŞİMİ ONAYLA
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, nextTick, onMounted } from 'vue';

const orders = ref([]);
const expandedOrderId = ref(null);
const expandedDays = ref([]); // Akordeon günleri
const message = ref('');

const confirmDialog = ref({ show: false, text: '', onConfirm: null });

const exchangeModalOpen = ref(false);
const currentExchangeOrder = ref(null);
const exchangeCart = ref([]);
const exchangeBarcode = ref('');
const exchangeBarcodeRef = ref(null);
const exchangePayment = ref('');

// SİPARİŞLERİ GÜN BAZINDA GRUPLA (Yeniden Eskiye)
const groupedOrders = computed(() => {
  const groups = {};
  orders.value.forEach(order => {
    // "2026-05-23T10:30:00" formatından "2026-05-23" alır
    const dateObj = new Date(order.date);
    // Saat dilimi kaymalarını önlemek için yerel tarihi kullanıyoruz
    const dayStr = `${dateObj.getFullYear()}-${String(dateObj.getMonth() + 1).padStart(2, '0')}-${String(dateObj.getDate()).padStart(2, '0')}`;
    
    if (!groups[dayStr]) groups[dayStr] = [];
    groups[dayStr].push(order);
  });

  // Tarihleri yeniden eskiye sırala
  return Object.keys(groups).sort().reverse().reduce((obj, key) => {
    obj[key] = groups[key];
    return obj;
  }, {});
});

const toggleDay = (day) => {
  if (expandedDays.value.includes(day)) expandedDays.value = expandedDays.value.filter(d => d !== day);
  else expandedDays.value.push(day);
};

const formatDayToTurkish = (dateString) => {
  const options = { year: 'numeric', month: 'long', day: 'numeric', weekday: 'long' };
  return new Date(dateString).toLocaleDateString('tr-TR', options);
};

const fetchOrders = async () => {
  try {
    const response = await fetch('/api/sales');
    const data = await response.json();
    orders.value = data.sort((a, b) => b.id - a.id);
    
    // Yüklendiğinde en güncel günü otomatik aç
    if (Object.keys(groupedOrders.value).length > 0 && expandedDays.value.length === 0) {
      expandedDays.value.push(Object.keys(groupedOrders.value)[0]);
    }
  } catch (error) { console.error(error); }
};

const toggleOrder = (id) => { expandedOrderId.value = expandedOrderId.value === id ? null : id; };

const openConfirm = (text, callback) => { confirmDialog.value = { show: true, text, onConfirm: callback }; };
const executeConfirm = () => { if (confirmDialog.value.onConfirm) confirmDialog.value.onConfirm(); confirmDialog.value.show = false; };

const returnItem = (order, item) => {
  openConfirm(`${item.name} ürününü iade almak istediğinize emin misiniz?`, async () => {
    
    let refundAmount = 0;
    
    // EĞER SİPARİŞTEKİ TEK VEYA SON ÜRÜN İADE EDİLİYORSA:
    // Backend zaten bu siparişi komple sileceği için arayüzden direkt siparişin cirodaki değerini gönderiyoruz.
    if (order.items && order.items.length === 1) {
      refundAmount = order.total_price;
    } 
    // Siparişte birden fazla ürün varsa ve sadece biri iade ediliyorsa:
    // Ürünün sipariş içindeki fiyat ağırlığı oranına göre kasadan düşülecek net payı buluyoruz.
    else if (order.items && order.items.length > 1) {
      const remainingBaseTotal = order.items.reduce((sum, i) => sum + (i.price * i.qty), 0);
      const itemBaseTotal = item.price * item.qty;
      const proportion = remainingBaseTotal > 0 ? (itemBaseTotal / remainingBaseTotal) : 1;
      
      refundAmount = Number((order.total_price * proportion).toFixed(2));
    } 
    else {
      refundAmount = item.price * item.qty;
    }

    try {
      const response = await fetch('/api/sales/return-item', {
        method: 'POST', 
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ 
          sale_id: order.id, 
          item_id: item.item_id, 
          barcode: item.barcode, 
          qty: item.qty, 
          refund_amount: refundAmount, 
          payment_method: order.payment_method 
        })
      });
      
      const data = await response.json();
      if (data.success) { 
        message.value = `✓ İADE BAŞARILI. Taksit komisyon bakiyeleri temizlendi ve bakiye düşüldü.`; 
        fetchOrders(); 
      }
    } catch (error) { 
      console.error("İade sırasında hata:", error); 
    }
  });
};

const oldExchangeItems = computed(() => exchangeCart.value.filter(i => !i.isNew));
const newExchangeItems = computed(() => exchangeCart.value.filter(i => i.isNew));
const newOrderTotal = computed(() => {
  if (!currentExchangeOrder.value) return 0;

  // 1. Yeni Sepetin Ham (İndirimsiz) Tutarı
  const newCartSubtotal = exchangeCart.value.reduce((sum, item) => sum + ((item.price || item.sale_price) * item.qty), 0);

  // 2. Eski Siparişin Kasaya Yansıyan Net Tutarı
  const oldPaidTotal = Number(currentExchangeOrder.value.total_price);

  // 3. Eski Siparişin Ham (İndirimsiz) Tutarı (Canlı fiyata değil, fiş fiyatına bakar)
  const oldRawCartSubtotal = currentExchangeOrder.value.items.reduce((sum, item) => sum + (item.price * item.qty), 0);

  // 4. İndirim Oranı (Eski Net / Eski Ham)
  const discountRatio = oldRawCartSubtotal > 0 ? (oldPaidTotal / oldRawCartSubtotal) : 1;

  // 5. Yeni Sipariş Tutarı
  const totalWithRules = newCartSubtotal * discountRatio;

  return Number(totalWithRules.toFixed(2));
});
const oldOrderTotal = computed(() => currentExchangeOrder.value ? Number(currentExchangeOrder.value.total_price) : 0);
const diffAmount = computed(() => Number((newOrderTotal.value - oldOrderTotal.value).toFixed(2)));

const openExchangeModal = (order) => {
  currentExchangeOrder.value = order;
  exchangeCart.value = JSON.parse(JSON.stringify(order.items)).map(i => ({...i, isNew: false})); 
  exchangePayment.value = ''; exchangeModalOpen.value = true;
  nextTick(() => { exchangeBarcodeRef.value?.focus(); });
};

const closeExchangeModal = () => { exchangeModalOpen.value = false; currentExchangeOrder.value = null; exchangeCart.value = []; exchangePayment.value = ''; };

const removeItemFromExchange = (item) => {
  const index = exchangeCart.value.findIndex(i => i === item);
  if (index !== -1) exchangeCart.value.splice(index, 1);
};

const scanForExchange = async () => {
  if (!exchangeBarcode.value) return;
  const code = exchangeBarcode.value.trim(); exchangeBarcode.value = ''; 
  try {
    const response = await fetch(`/api/products/barcode/${code}`);
    const product = await response.json();
    if (product && !product.error) {
      const existingItem = exchangeCart.value.find(i => i.barcode === product.barcode && i.isNew);
      if (existingItem) existingItem.qty += 1;
      else exchangeCart.value.push({ ...product, price: product.sale_price, qty: 1, isNew: true });
    } else { message.value = "ÜRÜN BULUNAMADI!"; }
  } catch (error) { console.error(error); }
  nextTick(() => { exchangeBarcodeRef.value?.focus(); });
};

const requestConfirmExchange = () => {
  openConfirm("Siparişi güncelleyip değişimi onaylıyor musunuz?", async () => {
    try {
      const response = await fetch('/api/sales/exchange', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ 
          sale_id: currentExchangeOrder.value.id, 
          new_cart: exchangeCart.value, 
          new_total_price: newOrderTotal.value, 
          diff_payment_method: diffAmount.value !== 0 ? exchangePayment.value : null,
          old_payment_method: currentExchangeOrder.value.payment_method,
          diff_amount: diffAmount.value
        })
      });
      const data = await response.json();
      if (data.success) { message.value = "✓ DEĞİŞİM BAŞARIYLA TAMAMLANDI!"; closeExchangeModal(); fetchOrders(); }
    } catch (error) { console.error(error); }
  });
};

onMounted(() => { fetchOrders(); });
</script>

<style scoped>
.orders-container { width: 100%; padding-bottom: 50px; }
.section-title { font-family: 'Playfair Display', serif; color: #000; font-size: 1.25rem; margin-bottom: 30px; text-transform: uppercase; letter-spacing: 1px; font-weight: 600; }

.black-btn { width: 100%; padding: 15px; background: #000; color: #fff; border: none; font-weight: 700; cursor: pointer; transition: 0.3s; }
.black-btn:hover:not(:disabled) { background: #333; }
.black-btn:disabled { background: #ccc; cursor: not-allowed; }

/* AKORDEON GÜN STİLLERİ */
.day-accordion { margin-bottom: 25px; border: 2px solid #000; background: #fff; }
.day-header { display: flex; justify-content: space-between; align-items: center; padding: 15px 25px; background: #000; color: #fff; cursor: pointer; transition: 0.3s; }
.day-header:hover { background: #333; }
.active-day { background: #000; }
.day-title { font-size: 1.1rem; font-weight: 800; letter-spacing: 1px; text-transform: uppercase;}
.day-summary { display: flex; gap: 20px; font-size: 0.9rem; font-weight: 600; }
.day-content { padding: 20px; background: #fdfdfd; }

.order-card { border: 1px solid #ced4da; margin-bottom: 15px; background: #fff; }
.order-header { display: flex; justify-content: space-between; align-items: center; padding: 15px 20px; cursor: pointer; background: #f4f6f8; transition: background 0.3s; }
.order-header:hover { background: #eef2f5; }
.order-info { display: flex; flex-direction: column; gap: 5px; }
.order-id { font-weight: 800; font-size: 1rem; }
.order-date { color: #555; font-size: 0.8rem; }
.order-summary-inline { display: flex; align-items: center; gap: 15px; }
.payment-badge { background: #e2e6ea; padding: 5px 10px; font-size: 0.7rem; font-weight: 700; text-transform: uppercase;}
.discount-badge { background: #ffe2e5; color: #d93025; padding: 5px 10px; font-size: 0.7rem; font-weight: 700; }
.order-total { font-weight: 800; font-size: 1.1rem; min-width: 90px; text-align: right; }
.order-details { padding: 20px; border-top: 1px solid #ced4da; }
.details-action-bar { display: flex; justify-content: flex-end; margin-bottom: 15px; }

.aura-table { width: 100%; border-collapse: collapse; text-align: left; }
.aura-table th, .aura-table td { padding: 10px; border-bottom: 1px solid #eef2f5; font-size: 0.85rem; vertical-align: middle; }
.aura-table th { font-weight: 700; color: #555; font-size: 0.75rem; text-transform: uppercase; background: #f4f6f8;}
.fw-bold { font-weight: 700; text-transform: uppercase; color: #000; }
.barcode-text { font-family: monospace; background: #f4f6f8; padding: 3px 6px; }
.mb-20 { margin-bottom: 20px; }

.action-btn { background: transparent; border: 1px solid #000; color: #000; padding: 8px 15px; font-size: 0.7rem; font-weight: 700; cursor: pointer; transition: 0.3s; }
.return-btn:hover { background: #d93025; color: #fff; border-color: #d93025; }

/* MODALLAR */
.modal-overlay { position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; background: rgba(0,0,0,0.7); display: flex; justify-content: center; align-items: center; z-index: 9999; backdrop-filter: blur(2px); }
.modal-content { background: #ffffff; padding: 40px; width: 450px; border: 2px solid #000; text-align: center; }

/* DEĞİŞİM MODALI */
.exchange-modal-box { background: #fff; padding: 30px; width: 1100px; max-width: 95vw; border: 2px solid #000; max-height: 90vh; display: flex; flex-direction: column; box-shadow: 0 15px 40px rgba(0,0,0,0.3); text-align: left; }
.modal-header { display: flex; justify-content: space-between; align-items: center; border-bottom: 2px solid #000; padding-bottom: 15px; margin-bottom: 20px; flex-shrink: 0; }
.modal-header h2 { font-family: 'Playfair Display', serif; margin: 0; font-size: 1.4rem; color: #000;}
.close-btn { background: transparent; border: none; font-size: 1.5rem; cursor: pointer; color: #000;}
.close-btn:hover { color: #d93025; }
.scanner-input { width: 100%; padding: 15px; font-size: 1.2rem; text-align: center; border: 2px solid #ced4da; outline: none; margin-bottom: 20px; background: #f4f6f8; flex-shrink: 0; font-weight: 600;}
.exchange-layout { display: flex; gap: 30px; flex-grow: 1; overflow: hidden; }

/* SOL: AYRIŞTIRILMIŞ SEPET */
.cart-section { flex: 2; display: flex; flex-direction: column; gap: 20px; overflow-y: auto; padding-right: 10px;}
.table-container { border: 1px solid #ced4da; }
.cart-title { font-size: 0.8rem; background: #f4f6f8; padding: 12px; margin: 0; border-bottom: 2px solid #000; font-weight: 700; color: #555; text-transform: uppercase; letter-spacing: 1px;}
.new-title { background: #e8f5e9; color: #28a745; border-bottom-color: #28a745; }

/* SAĞ: ÖZET VE ONAY */
.summary-section { flex: 1; display: flex; flex-direction: column;}
.summary-box { border: 1px solid #ced4da; padding: 25px; background: #fdfdfd; flex-grow: 1; }
.summary-row { display: flex; justify-content: space-between; margin-bottom: 15px; font-weight: 600; color: #333;}
.diff-row { font-size: 1.2rem; font-weight: 800; margin-top: 15px; }
.diff-row.positive { color: #28a745; }
.diff-row.negative { color: #d93025; }
.payment-title { font-size: 0.85rem; font-weight: 700; margin-bottom: 10px; color: #555; }
.payment-methods { display: flex; gap: 10px; }
.pay-btn { flex: 1; padding: 12px; border: 2px solid #eef2f5; background: #f4f6f8; font-size: 0.85rem; color: #555; cursor: pointer; font-weight: 700;}
.pay-btn.selected { border: 2px solid #000; background: #ffffff; color: #000; }
.qty-input { width: 60px; padding: 8px; text-align: center; border: 1px solid #ccc; font-weight: 600; outline: none; }
.remove-btn { background: transparent; border: none; color: #d93025; font-size: 1.2rem; cursor: pointer; font-weight: bold;}
.cancel-btn { background: #fff; color: #000; border: 2px solid #000; padding: 15px; font-weight: 700; cursor: pointer; transition: 0.3s; }
.cancel-btn:hover { background: #f4f6f8; }
.empty-state { text-align: center; color: #888; padding: 25px; font-style: italic; background: #fff;}
</style>