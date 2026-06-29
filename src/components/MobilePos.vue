<template>
  <div class="mobile-pos-container">
    
    <div class="top-action-bar">
      <button class="cam-btn" :class="isScanning ? 'stop-cam' : 'start-cam'" @click="toggleCamera">
        {{ isScanning ? 'KAMERAYI DURDUR 🛑' : 'KAMERAYLA OKUT 📷' }}
      </button>
    </div>

    <div class="scanner-wrapper" v-show="isScanning">
      <div id="reader" class="reader-box"></div>
      <p class="scanner-hint">Barkodu çerçevenin içine hizalayın</p>
    </div>

    <div class="manual-entry">
      <input v-model="manualBarcode" @keyup.enter="processScannedCode(manualBarcode)" type="text" placeholder="Barkodu elle girin..." class="mobile-input" />
      <button @click="processScannedCode(manualBarcode)" class="black-btn small-btn">EKLE</button>
    </div>

    <div v-if="toastMessage" class="toast-alert" :class="toastType">
      {{ toastMessage }}
    </div>

    <div class="cart-section">
      <h3 class="cart-title">SEPET ({{ totalItems }} Ürün)</h3>
      
      <div class="cart-items">
        <div v-for="item in cart" :key="item.barcode" class="cart-item-card">
          <div class="item-info">
            <div class="item-name">{{ item.name }} ({{ item.size }}) <span v-if="item.color && item.color !== '-'">- {{ item.color }}</span></div>
            <div class="item-price">{{ item.sale_price }} ₺</div>
          </div>
          <div class="item-actions">
            <button class="qty-btn" @click="decreaseQty(item)">-</button>
            <span class="qty-display">{{ item.qty }}</span>
            <button class="qty-btn" @click="increaseQty(item)">+</button>
            <button class="del-btn" @click="removeFromCart(item)">✕</button>
          </div>
        </div>
        
        <div v-if="cart.length === 0" class="empty-cart">
          Sepet boş. Ürün eklemek için kamerayı açın veya barkod girin.
        </div>
      </div>
    </div>

    <div class="checkout-footer">
      
      <div class="summary-details" v-if="discountType">
        <div class="summary-row small-row"><span>Ara Toplam:</span><span>{{ subTotal.toFixed(2) }} ₺</span></div>
        <div class="summary-row small-row discount-text"><span>İskonto ({{ discountType }}):</span><span>-{{ discountAmount.toFixed(2) }} ₺</span></div>
      </div>

      <div class="summary-row">
        <span>Genel Toplam:</span>
        <span class="total-price">{{ grandTotal.toFixed(2) }} ₺</span>
      </div>
      
      <button class="discount-btn" @click="openDiscountModal" :disabled="cart.length === 0">
        {{ discountType ? 'İSKONTOYU İPTAL ET' : 'İSKONTO UYGULA' }}
      </button>

      <div class="payment-buttons">
        <button class="pay-btn cash-btn" :disabled="cart.length === 0" @click="completeSale('Nakit')">NAKİT</button>
        <button class="pay-btn card-btn" :disabled="cart.length === 0" @click="completeSale('Kredi Kartı')">KART</button>
        <button class="pay-btn install-btn" :disabled="cart.length === 0" @click="completeSale('Kredi Kartı + Taksitli')">TAKSİT</button>
      </div>
    </div>

    <div class="modal-overlay" v-if="showDiscountModal" @click.self="showDiscountModal = false">
      <div class="modal-content">
        <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 15px; border-bottom: 2px solid #000; padding-bottom: 10px;">
          <h3 style="margin: 0; font-family: 'Playfair Display', serif; font-size: 1.1rem;">İSKONTO TÜRÜ</h3>
          <button class="close-modal-btn" @click="showDiscountModal = false">✕</button>
        </div>

        <div class="payment-methods" style="margin-bottom: 15px;">
          <button class="pay-btn mode-btn" :class="{'selected': tempDiscountType === 'Minimum'}" @click="tempDiscountType = 'Minimum'">MİNİMUM</button>
          <button class="pay-btn mode-btn" :class="{'selected': tempDiscountType === 'Özel'}" @click="tempDiscountType = 'Özel'">ÖZEL</button>
          <button class="pay-btn mode-btn" :class="{'selected': tempDiscountType === 'Çalışan'}" @click="tempDiscountType = 'Çalışan'">ÇALIŞAN</button>
        </div>

        <div class="installment-section">
          
          <div v-if="tempDiscountType === 'Minimum'">
            <p style="font-weight: 800; margin-bottom: 8px;">MİNİMUM KURAL SETİ</p>
            <ul style="padding-left: 20px; margin: 0; line-height: 1.5; font-size: 0.85rem;">
              <li>1000 ₺ altı: <strong>49 ₺</strong> indirim</li>
              <li>1000 - 2500 ₺ arası: <strong>99 ₺</strong> indirim</li>
              <li>2500 ₺ ve üzeri: <strong>149 ₺</strong> indirim</li>
            </ul>
          </div>

          <div v-if="tempDiscountType === 'Özel'">
            <p style="font-weight: 800; margin-bottom: 8px;">ÖZEL YENİ TUTAR GİRİŞİ</p>
            <p style="color: #d93025; font-weight: 700; margin-bottom: 10px; font-size: 0.85rem;">En düşük tutar: {{ (subTotal * 0.88).toFixed(2) }} ₺</p>
            <input type="number" v-model.number="customNewTotal" class="mobile-input w-100" placeholder="Yeni Tutarı Giriniz..." />
          </div>

          <div v-if="tempDiscountType === 'Çalışan'">
            <p style="font-weight: 800; margin-bottom: 8px;">ÇALIŞAN İNDİRİMİ</p>
            <p style="margin: 0; line-height: 1.4; font-size: 0.85rem;">Sepet alış fiyatı üzerinden <br> <strong>(Alış Fiyatı x 1.1)</strong> hesaplanır.</p>
          </div>

        </div>

        <div class="modal-actions">
          <button class="cancel-btn" @click="showDiscountModal = false">İPTAL</button>
          <button class="confirm-btn" @click="confirmDiscount">UYGULA</button>
        </div>
      </div>
    </div>

  </div>
</template>

<script setup>
import { ref, computed, onMounted, onUnmounted } from 'vue';
import { Html5Qrcode } from 'html5-qrcode';

const isScanning = ref(false);
let html5QrCode = null;

const manualBarcode = ref('');
const inventory = ref([]);
const cart = ref([]);

const toastMessage = ref('');
const toastType = ref('success');

// İSKONTO STATE'LERİ
const discountType = ref(null); 
const showDiscountModal = ref(false);
const tempDiscountType = ref('Minimum');
const customNewTotal = ref(null);

const fetchInventory = async () => {
  try {
    const response = await fetch('/api/inventory');
    inventory.value = await response.json();
  } catch (error) {
    showToast('Envanter yüklenemedi!', 'error');
  }
};

onMounted(() => { fetchInventory(); });

onUnmounted(() => {
  if (isScanning.value && html5QrCode) {
    html5QrCode.stop().catch(err => console.error(err));
  }
});

const toggleCamera = () => {
  if (isScanning.value) stopCamera();
  else startCamera();
};

const startCamera = () => {
  isScanning.value = true;
  html5QrCode = new Html5Qrcode("reader");
  html5QrCode.start(
    { facingMode: "environment" },
    { fps: 15, qrbox: { width: 250, height: 120 } },
    (decodedText) => {
      processScannedCode(decodedText);
      stopCamera(); 
      showToast(`Okundu: ${decodedText}`, 'success');
    },
    (errorMessage) => {}
  ).catch(err => {
    isScanning.value = false;
    showToast('Kamera başlatılamadı!', 'error');
  });
};

const stopCamera = () => {
  if (html5QrCode) {
    html5QrCode.stop().then(() => {
      html5QrCode.clear();
      isScanning.value = false;
    }).catch(err => console.error(err));
  }
};

const processScannedCode = (code) => {
  if (!code) return;
  const barcodeStr = code.trim();
  manualBarcode.value = '';

  const product = inventory.value.find(p => p.barcode === barcodeStr);
  if (!product) {
    showToast(`HATA: ${barcodeStr} sistemde yok!`, 'error');
    return;
  }

  if (product.stock <= 0) showToast(`DİKKAT: ${product.name} stoğu tükenmiş!`, 'error');

  const existingItem = cart.value.find(item => item.barcode === barcodeStr);
  if (existingItem) {
    if (existingItem.qty < product.stock) existingItem.qty++;
    else showToast('Yetersiz stok!', 'error');
  } else {
    cart.value.push({ ...product, qty: 1 });
  }
  
  // Sepet değiştiğinde iskontoyu otomatik iptal et
  discountType.value = null;
  customNewTotal.value = null;

  if (!isScanning.value) showToast('Sepete eklendi.', 'success');
};

const increaseQty = (item) => {
  const invItem = inventory.value.find(p => p.barcode === item.barcode);
  if (item.qty < invItem.stock) {
    item.qty++;
    discountType.value = null; // Sıfırla
  } else showToast('Maksimum stoka ulaşıldı!', 'error');
};

const decreaseQty = (item) => {
  if (item.qty > 1) {
    item.qty--;
    discountType.value = null; // Sıfırla
  } else removeFromCart(item);
};

const removeFromCart = (item) => { 
  cart.value = cart.value.filter(i => i.barcode !== item.barcode); 
  discountType.value = null; // Sıfırla
};

const totalItems = computed(() => cart.value.reduce((sum, i) => sum + i.qty, 0));

// --- YENİ HESAPLAMALAR (İSKONTO DESTEKLİ) ---
const subTotal = computed(() => cart.value.reduce((sum, item) => sum + (item.sale_price * item.qty), 0));

const discountAmount = computed(() => {
  if (!discountType.value || subTotal.value <= 0) return 0;

  if (discountType.value === 'Minimum') {
    if (subTotal.value < 1000) return 49;
    else if (subTotal.value < 2500) return 99;
    else return 149;
  }
  if (discountType.value === 'Çalışan') {
    const employeeTotal = cart.value.reduce((sum, item) => sum + ((item.purchase_price || 0) * 1.1 * item.qty), 0);
    const calcDiscount = subTotal.value - employeeTotal;
    return calcDiscount > 0 ? calcDiscount : 0; 
  }
  if (discountType.value === 'Özel') {
    return subTotal.value - customNewTotal.value;
  }
  return 0;
});

const grandTotal = computed(() => subTotal.value - discountAmount.value);
const cartTotal = computed(() => grandTotal.value); // Footer ekranı için köprü

// --- İSKONTO MODAL İŞLEMLERİ ---
const openDiscountModal = () => {
  if (discountType.value) {
    discountType.value = null;
    customNewTotal.value = null;
  } else {
    tempDiscountType.value = 'Minimum';
    customNewTotal.value = null;
    showDiscountModal.value = true;
  }
};

const confirmDiscount = () => {
  if (tempDiscountType.value === 'Özel') {
    const minAllowedTotal = subTotal.value * 0.88; 
    
    if (!customNewTotal.value || customNewTotal.value <= 0) {
      showToast("Lütfen geçerli bir tutar giriniz.", "error"); return;
    }
    if (customNewTotal.value < minAllowedTotal) {
      showToast(`Max %12 indirim! En düşük: ${minAllowedTotal.toFixed(2)} ₺`, "error"); return;
    }
    if (customNewTotal.value >= subTotal.value) {
      showToast("Yeni tutar ara toplamdan küçük olmalıdır.", "error"); return;
    }
  }

  discountType.value = tempDiscountType.value;
  showDiscountModal.value = false;
};

// --- SATIŞ İŞLEMİ ---
const completeSale = async (paymentMethod) => {
  if (cart.value.length === 0) return;

  let finalTotal = grandTotal.value;
  if (paymentMethod === 'Kredi Kartı + Taksitli') {
    const rawTotal = grandTotal.value * 1.08;
    finalTotal = Math.floor(rawTotal / 5) * 5; 
  }

  if (!confirm(`Toplam Tutar: ${finalTotal.toFixed(2)} ₺\nÖdeme: ${paymentMethod}\nOnaylıyor musunuz?`)) return;

  try {
    const response = await fetch('/api/sales', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ 
        cart: cart.value, 
        total_price: finalTotal, 
        discount_rate: discountType.value ? discountAmount.value : 0, 
        payment_method: paymentMethod 
      })
    });

    const data = await response.json();
    if (data.success) {
      showToast('✓ SATIŞ TAMAMLANDI!', 'success');
      cart.value = [];
      discountType.value = null;
      customNewTotal.value = null;
      fetchInventory(); 
    } else showToast('Satış hatası!', 'error');
  } catch (error) { showToast('Sunucuya ulaşılamıyor!', 'error'); }
};

const showToast = (msg, type) => {
  toastMessage.value = msg; toastType.value = type;
  setTimeout(() => { toastMessage.value = ''; }, 2500);
};
</script>

<style scoped>
.mobile-pos-container { width: 100%; display: flex; flex-direction: column; height: calc(100vh - 70px); background: #f4f6f8; font-family: 'Inter', sans-serif;}

.top-action-bar { padding: 15px; background: #fff; border-bottom: 2px solid #000; flex-shrink: 0;}
.cam-btn { width: 100%; padding: 15px; font-size: 1rem; font-weight: 800; border: none; cursor: pointer; letter-spacing: 1px;}
.start-cam { background: #000; color: #fff; }
.stop-cam { background: #d93025; color: #fff; }

.scanner-wrapper { background: #000; padding: 15px; position: relative; flex-shrink: 0;}
.reader-box { width: 100%; border: 3px dashed #28a745; background: #fff; overflow: hidden; }
.scanner-hint { color: #fff; text-align: center; font-size: 0.8rem; margin-top: 10px; font-weight: 600; letter-spacing: 1px; }

.manual-entry { display: flex; gap: 10px; padding: 15px; background: #fff; border-bottom: 1px solid #ccc; flex-shrink: 0;}
.mobile-input { flex: 1; padding: 12px; font-size: 1rem; border: 2px solid #a0a0a0; font-weight: 700; text-align: center; outline: none; }
.mobile-input:focus { border-color: #000; }
.w-100 { width: 100%; border: 2px solid #000; }
.small-btn { padding: 0 15px; font-size: 0.9rem; }

.toast-alert { padding: 12px; text-align: center; font-weight: 800; font-size: 0.85rem; letter-spacing: 1px;}
.success { background: #e8f5e9; color: #28a745; border-bottom: 2px solid #28a745; }
.error { background: #ffe2e5; color: #d93025; border-bottom: 2px solid #d93025; }

/* SEPET EKRANI */
.cart-section { flex-grow: 1; overflow-y: auto; padding: 15px; padding-bottom: 260px; } /* Footer büyüdüğü için boşluk artırıldı */
.cart-title { font-size: 0.9rem; font-weight: 800; color: #555; margin-bottom: 15px; text-transform: uppercase; border-bottom: 2px solid #000; padding-bottom: 5px; margin-top: 0;}
.cart-items { display: flex; flex-direction: column; gap: 10px; }
.cart-item-card { background: #fff; padding: 15px; border: 1px solid #ced4da; display: flex; flex-direction: column; gap: 12px; box-shadow: 0 2px 5px rgba(0,0,0,0.03);}
.item-info { display: flex; justify-content: space-between; align-items: flex-start; font-weight: 800;}
.item-name { font-size: 0.95rem; color: #000; line-height: 1.3;}
.item-price { font-size: 1.1rem; color: #28a745; }
.item-actions { display: flex; align-items: center; justify-content: space-between; background: #f4f6f8; padding: 8px 12px; border: 1px solid #e0e0e0; }
.qty-btn { background: #fff; border: 2px solid #000; width: 35px; height: 35px; font-size: 1.2rem; font-weight: 900; cursor: pointer; display: flex; justify-content: center; align-items: center; }
.qty-display { font-size: 1.1rem; font-weight: 900; width: 40px; text-align: center;}
.del-btn { background: transparent; color: #d93025; border: 2px solid #d93025; width: 35px; height: 35px; font-size: 1rem; cursor: pointer; font-weight: 900; display: flex; justify-content: center; align-items: center;}
.empty-cart { text-align: center; padding: 40px 20px; color: #888; font-weight: 600; font-style: italic; font-size: 0.9rem; }

/* ALT TOPLAM VE ÖDEME FOOTER'I */
.checkout-footer { position: fixed; bottom: 0; left: 0; width: 100vw; background: #fff; border-top: 3px solid #000; padding: 15px; box-shadow: 0 -5px 20px rgba(0,0,0,0.15); z-index: 100; }
@media (min-width: 769px) { .checkout-footer { left: 240px; width: calc(100vw - 240px); } }

.summary-details { margin-bottom: 10px; border-bottom: 1px dashed #ccc; padding-bottom: 5px; }
.small-row { font-size: 0.9rem !important; color: #555 !important; margin-bottom: 5px !important; }
.discount-text { color: #d93025 !important; }

.summary-row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px; font-size: 1.1rem; font-weight: 800; color: #000; }
.total-price { font-size: 1.6rem; color: #000; font-family: monospace; }

.discount-btn { width: 100%; padding: 12px; border: 2px solid #000; background: #fff; font-weight: 800; font-size: 0.85rem; cursor: pointer; margin-bottom: 12px; transition: 0.3s; }
.discount-btn:disabled { border-color: #ccc; color: #ccc; cursor: not-allowed; }

.payment-buttons { display: flex; gap: 8px; }
.pay-btn { flex: 1; padding: 15px 5px; font-size: 0.8rem; font-weight: 800; border: none; color: #fff; cursor: pointer; letter-spacing: 0.5px; }
.mode-btn { border: 2px solid #ced4da; background: #fff; color: #000; }
.mode-btn.selected { border-color: #000; background: #000; color: #fff; }
.cash-btn { background: #28a745; }
.card-btn { background: #0056b3; }
.install-btn { background: #6f42c1; }
.pay-btn:disabled { background: #ccc; cursor: not-allowed; }
.black-btn { background: #000; color: #fff; border: none; font-weight: 700; cursor: pointer; transition: 0.3s; }

/* MODALLAR */
.modal-overlay { position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; background: rgba(0,0,0,0.7); display: flex; justify-content: center; align-items: center; z-index: 9999; backdrop-filter: blur(2px); }
.modal-content { background: #ffffff; padding: 25px; width: 90%; max-width: 400px; border: 2px solid #000; box-shadow: 0 10px 40px rgba(0,0,0,0.3); }
.close-modal-btn { background: transparent; border: none; font-size: 1.5rem; color: #000; cursor: pointer; }
.installment-section { background: #f9f9f9; padding: 15px; border: 1px solid #ced4da; text-align: left; }
.modal-actions { display: flex; gap: 10px; margin-top: 15px; }
.cancel-btn { flex: 1; padding: 12px; border: 2px solid #000; background: #fff; color: #000; font-weight: 800; }
.confirm-btn { flex: 1; padding: 12px; border: none; background: #000; color: #fff; font-weight: 800; }
</style>