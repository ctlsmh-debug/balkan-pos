<template>
  <div class="pos-container">
    
    <div class="scanner-section">
      <input 
        ref="barcodeInputRef"
        v-model="barcodeInput" 
        @keyup.enter="scanBarcode"
        type="text" 
        class="scanner-input"
        placeholder="BARKOD OKUTUNUZ..." 
        autofocus
      />
    </div>

    <div class="modal-overlay" v-if="message" @click.self="closeMessage">
      <div class="modal-content">
        <h2 style="font-family: 'Playfair Display', serif; margin-bottom: 20px;">BİLGİLENDİRME</h2>
        <p style="font-weight: 600; font-size: 1rem; margin-bottom: 30px; line-height: 1.5;">{{ message }}</p>
        <button @click="closeMessage" class="black-btn" style="width: 100%; padding: 15px;">TAMAM</button>
      </div>
    </div>

    <div class="pos-layout">
      <div class="cart-section">
        <table class="aura-table">
          <thead>
            <tr>
              <th>Ürün Adı</th>
              <th>Beden</th>
              <th>Barkod</th>
              <th style="text-align: center;">Adet</th>
              <th style="text-align: right;">Birim Fiyat</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(item, index) in cart" :key="index">
              <td class="fw-bold">{{ item.name }}</td>
              <td>{{ item.size }}</td>
              <td class="barcode-text">{{ item.barcode }}</td>
              <td style="text-align: center; font-weight: 600;">{{ item.qty }}</td>
              <td style="text-align: right;">{{ item.sale_price }} ₺</td>
              <td style="text-align: center;">
                <button class="remove-btn" @click="removeFromCart(index)">✕</button>
              </td>
            </tr>
            <tr v-if="cart.length === 0">
              <td colspan="6" class="empty-state">SEPETİNİZ ŞU AN BOŞ. ÜRÜN OKUTUNUZ.</td>
            </tr>
          </tbody>
        </table>
      </div>

      <div class="summary-section">
        <div class="summary-box">
          <div class="summary-row">
            <span>Ara Toplam:</span>
            <span>{{ subTotal.toFixed(2) }} ₺</span>
          </div>
          <div class="summary-row discount-row" v-if="discountType">
            <span>İskonto ({{ discountType }}):</span>
            <span>-{{ discountAmount.toFixed(2) }} ₺</span>
          </div>
          <hr>
          <div class="summary-row total-row">
            <span>GENEL TOPLAM:</span>
            <span>{{ grandTotal.toFixed(2) }} ₺</span>
          </div>

          <button class="discount-btn" @click="openDiscountModal" :disabled="cart.length === 0">
            {{ discountType ? 'İSKONTOYU İPTAL ET' : 'İSKONTO UYGULA' }}
          </button>
          
          <button class="checkout-btn" :disabled="cart.length === 0" @click="proceedToPayment">
            DEVAM ET
          </button>
        </div>
      </div>
    </div>

    <div class="modal-overlay" v-if="showDiscountModal" @click.self="showDiscountModal = false">
      <div class="modal-content" style="width: 550px;">
        <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 20px; border-bottom: 2px solid #000; padding-bottom: 15px;">
          <h2 style="margin: 0; font-family: 'Playfair Display', serif;">İSKONTO TÜRÜNÜ SEÇİNİZ</h2>
          <button class="close-modal-btn" @click="showDiscountModal = false">✕</button>
        </div>

        <div class="payment-methods">
          <button class="pay-btn" :class="{'selected': tempDiscountType === 'Minimum'}" @click="tempDiscountType = 'Minimum'">MİNİMUM</button>
          <button class="pay-btn" :class="{'selected': tempDiscountType === 'Özel'}" @click="tempDiscountType = 'Özel'">ÖZEL</button>
          <button class="pay-btn" :class="{'selected': tempDiscountType === 'Çalışan'}" @click="tempDiscountType = 'Çalışan'">ÇALIŞAN</button>
        </div>

        <div class="installment-section" style="text-align: left; background: #f9f9f9; padding: 20px; border-radius: 8px;">
          
          <div v-if="tempDiscountType === 'Minimum'">
            <p style="font-weight: 700; margin-bottom: 10px; color: #555;">MİNİMUM KURAL SETİ</p>
            <ul style="font-size: 0.9rem; line-height: 1.6; padding-left: 20px; color: #333;">
              <li><strong>1000 ₺ altı siparişlerde:</strong> 49 ₺ indirim</li>
              <li><strong>1000 - 2500 ₺ arası siparişlerde:</strong> 99 ₺ indirim</li>
              <li><strong>2500 ₺ ve üzeri siparişlerde:</strong> 149 ₺ indirim</li>
            </ul>
          </div>

          <div v-if="tempDiscountType === 'Özel'">
            <p style="font-weight: 700; margin-bottom: 10px; color: #555;">ÖZEL YENİ TUTAR GİRİŞİ</p>
            <p style="font-size: 0.85rem; color: #d93025; font-weight: 600; margin-bottom: 15px;">
              Maksimum %12 iskontoya izin verilmektedir. <br>
              İzin Verilen En Düşük Tutar: <strong>{{ (subTotal * 0.88).toFixed(2) }} ₺</strong>
            </p>
            <input type="number" v-model.number="customNewTotal" class="scanner-input" style="padding: 15px; font-size: 1.2rem;" placeholder="Yeni Tutarı Giriniz..." />
          </div>

          <div v-if="tempDiscountType === 'Çalışan'">
            <p style="font-weight: 700; margin-bottom: 10px; color: #555;">ÇALIŞAN İNDİRİMİ (Maliyet + %10)</p>
            <p style="font-size: 0.9rem; color: #333; line-height: 1.5;">
              Sepetteki ürünlerin <strong>"Alış Fiyatı x 1.1"</strong> formülüyle yeni tutarı otomatik hesaplanır ve aradaki fark iskonto olarak yansıtılır.
            </p>
          </div>

        </div>

        <div class="modal-actions" style="margin-top: 20px;">
          <button class="cancel-btn" @click="showDiscountModal = false">İPTAL</button>
          <button class="confirm-btn" @click="confirmDiscount">İSKONTOYU UYGULA</button>
        </div>
      </div>
    </div>

    <div class="modal-overlay" v-if="showPaymentModal" @click.self="cancelSale">
      <div class="modal-content">
        <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 20px; border-bottom: 2px solid #000; padding-bottom: 15px;">
          <h2 style="margin: 0; font-family: 'Playfair Display', serif;">ÖDEME YÖNTEMİ</h2>
          <button class="close-modal-btn" @click="cancelSale">✕</button>
        </div>

        <div class="payment-methods">
          <button class="pay-btn" :class="{'selected': paymentMethod === 'Kredi Kartı'}" @click="selectPaymentMethod('Kredi Kartı')">KREDİ KARTI</button>
          <button class="pay-btn" :class="{'selected': paymentMethod === 'Nakit'}" @click="selectPaymentMethod('Nakit')">NAKİT</button>
        </div>

        <div class="installment-section" v-if="paymentMethod === 'Kredi Kartı'">
          <p class="section-subtitle">ÇEKİM TÜRÜNÜ SEÇİNİZ</p>
          <div class="payment-methods">
            <button class="pay-btn installment-btn" :class="{'selected': !isInstallment}" @click="isInstallment = false">
              TEK ÇEKİM <br> 
              <span class="price-badge">{{ grandTotal.toFixed(2) }} ₺</span>
            </button>
            <button class="pay-btn installment-btn" :class="{'selected': isInstallment}" @click="isInstallment = true">
              TAKSİTLİ (%8 Vade F.) <br> 
              <span class="price-badge">{{ installmentTotal.toFixed(2) }} ₺</span>
            </button>
          </div>
        </div>

        <div class="modal-total">
          ÖDENECEK TUTAR: {{ finalPayableAmount.toFixed(2) }} ₺
        </div>

        <div class="modal-actions">
          <button class="cancel-btn" @click="cancelSale">İPTAL ET</button>
          <button class="confirm-btn" :disabled="!paymentMethod" @click="confirmSale">İŞLEMİ ONAYLA</button>
        </div>
      </div>
    </div>

  </div>
</template>

<script setup>
import { ref, computed, nextTick } from 'vue';

const barcodeInput = ref('');
const barcodeInputRef = ref(null);
const cart = ref([]);

// İSKONTO STATE'LERİ
const discountType = ref(null); // 'Minimum', 'Özel', 'Çalışan', null
const showDiscountModal = ref(false);
const tempDiscountType = ref('Minimum');
const customNewTotal = ref(null);

const showPaymentModal = ref(false);
const paymentMethod = ref('');
const isInstallment = ref(false);
const message = ref('');

const closeMessage = () => {
  message.value = '';
  nextTick(() => { barcodeInputRef.value?.focus(); });
};

// --- HESAPLAMALAR ---
const subTotal = computed(() => {
  return cart.value.reduce((sum, item) => sum + (item.sale_price * item.qty), 0);
});

// Yeni Gelişmiş İskonto Hesaplayıcı
const discountAmount = computed(() => {
  if (!discountType.value || subTotal.value <= 0) return 0;

  if (discountType.value === 'Minimum') {
    if (subTotal.value < 1000) return 49;
    else if (subTotal.value < 2500) return 99;
    else return 149;
  }

  if (discountType.value === 'Çalışan') {
    // Tüm sepetin alış fiyatları toplanır ve 1.1 ile çarpılır
    const employeeTotal = cart.value.reduce((sum, item) => sum + ((item.purchase_price || 0) * 1.1 * item.qty), 0);
    // İskonto miktarı = Ara Toplam - Yeni Çalışan Fiyatı
    const calcDiscount = subTotal.value - employeeTotal;
    return calcDiscount > 0 ? calcDiscount : 0; // Zarar engelleme
  }

  if (discountType.value === 'Özel') {
    return subTotal.value - customNewTotal.value;
  }

  return 0;
});

const grandTotal = computed(() => subTotal.value - discountAmount.value);

const installmentTotal = computed(() => {
  const rawInstallment = grandTotal.value * 1.08;
  return Math.floor(rawInstallment / 5) * 5; 
});

const finalPayableAmount = computed(() => {
  if (paymentMethod.value === 'Kredi Kartı' && isInstallment.value) {
    return installmentTotal.value;
  }
  return grandTotal.value;
});

// --- İSKONTO MODAL İŞLEMLERİ ---
const openDiscountModal = () => {
  if (discountType.value) {
    // Eğer iskonto varsa, butona tıklanınca iptal et
    discountType.value = null;
    customNewTotal.value = null;
    nextTick(() => { barcodeInputRef.value?.focus(); });
  } else {
    // İskonto yoksa modalı aç
    tempDiscountType.value = 'Minimum';
    customNewTotal.value = null; // Özel miktar için temizle
    showDiscountModal.value = true;
  }
};

const confirmDiscount = () => {
  if (tempDiscountType.value === 'Özel') {
    const minAllowedTotal = subTotal.value * 0.88; // Max %12 indirim kuralı
    
    if (!customNewTotal.value || customNewTotal.value <= 0) {
      alert("Lütfen geçerli bir tutar giriniz.");
      return;
    }
    if (customNewTotal.value < minAllowedTotal) {
      alert(`Maksimum %12 indirim yapabilirsiniz!\nİzin verilen en düşük tutar: ${minAllowedTotal.toFixed(2)} ₺`);
      return;
    }
    if (customNewTotal.value >= subTotal.value) {
      alert("Yeni tutar, mevcut ara toplamdan küçük olmalıdır.");
      return;
    }
  }

  discountType.value = tempDiscountType.value;
  showDiscountModal.value = false;
  nextTick(() => { barcodeInputRef.value?.focus(); });
};

// --- İŞLEMLER ---
const scanBarcode = async () => {
  if (!barcodeInput.value) return;
  const code = barcodeInput.value.trim();
  barcodeInput.value = ''; 

  try {
    const response = await fetch(`/api/products/barcode/${code}`);
    if (response.ok) {
        const product = await response.json();
        if (product && !product.error) {
          if (product.stock <= 0) {
            message.value = "BU ÜRÜNÜN STOĞU TÜKENMİŞTİR!";
          } else {
            const existingItem = cart.value.find(i => i.barcode === product.barcode);
            if (existingItem) {
              if (existingItem.qty < product.stock) existingItem.qty += 1;
              else message.value = "ENVANTERDE YETERLİ STOK BULUNMAMAKTADIR!";
            } else {
              cart.value.push({ ...product, qty: 1 });
            }
            // Sepet değiştiği an matematiği bozmamak için iskontoyu iptal et
            discountType.value = null;
          }
        } else { message.value = "ÜRÜN BULUNAMADI!"; }
    } else { message.value = "SİSTEME BAĞLANILAMADI."; }
  } catch (error) {
    console.error("Barkod okuma hatası:", error);
    message.value = "BARKOD OKUMA SIRASINDA BİR HATA OLUŞTU.";
  }
  nextTick(() => { barcodeInputRef.value?.focus(); });
};

const removeFromCart = (index) => {
    cart.value.splice(index, 1);
    // Sepet değiştiği an matematiği bozmamak için iskontoyu iptal et
    discountType.value = null;
    nextTick(() => { barcodeInputRef.value?.focus(); });
};

const proceedToPayment = () => {
  showPaymentModal.value = true;
};

const selectPaymentMethod = (method) => {
    paymentMethod.value = method;
    if (method !== 'Kredi Kartı') {
      isInstallment.value = false;
    }
};

const cancelSale = () => {
  showPaymentModal.value = false;
  paymentMethod.value = '';
  isInstallment.value = false;
  nextTick(() => { barcodeInputRef.value?.focus(); });
};

const confirmSale = async () => {
  if (!paymentMethod.value) return; 

  let finalPaymentMethod = paymentMethod.value;
  if (paymentMethod.value === 'Kredi Kartı') {
    finalPaymentMethod = isInstallment.value ? 'Kredi Kartı (Taksitli)' : 'Kredi Kartı (Tek Çekim)';
  }

  try {
    const response = await fetch('/api/sales', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        cart: cart.value,
        total_price: finalPayableAmount.value, 
        discount_rate: discountType.value ? discountAmount.value : 0, 
        payment_method: finalPaymentMethod
      })
    });

    const data = await response.json();
    if (data.success) {
      cart.value = [];
      discountType.value = null;
      customNewTotal.value = null;
      showPaymentModal.value = false;
      paymentMethod.value = '';
      isInstallment.value = false;
      
      message.value = '✓ SATIŞ BAŞARIYLA TAMAMLANDI! Stoklar güncellendi.';
    } else {
        message.value = 'HATA: ' + data.error;
    }
  } catch (error) {
    console.error("Satış hatası:", error);
    message.value = "SUNUCUYA BAĞLANIRKEN BİR HATA OLUŞTU.";
  }
};
</script>

<style scoped>
.pos-container { display: flex; flex-direction: column; gap: 20px; height: 100%; }

.scanner-section { width: 100%; margin-bottom: 10px; }
.scanner-input { width: 100%; padding: 25px; font-size: 1.5rem; text-align: center; outline: none; font-weight: 600; letter-spacing: 2px; border: 2px solid #a0a0a0; }
.scanner-input:focus { border-color: #000; box-shadow: 0 4px 12px rgba(0,0,0,0.08); }

.pos-layout { display: flex; gap: 30px; align-items: flex-start; flex-grow: 1; min-height: 500px; }
.cart-section { flex: 2; border: 1px solid #ced4da; overflow-y: auto; height: 100%; background: #ffffff; min-height: 400px; }

.aura-table { width: 100%; border-collapse: collapse; }
.aura-table th, .aura-table td { padding: 15px; border-bottom: 1px solid #eef2f5; font-size: 0.85rem; color: #000; }
.aura-table th { background-color: #f4f6f8; text-transform: uppercase; font-weight: 600; border-bottom: 2px solid #000; position: sticky; top: 0; z-index: 10; }
.barcode-text { font-family: monospace; letter-spacing: 1px; color: #555; background: #f4f6f8; padding: 4px 8px; font-size: 0.75rem; }
.fw-bold { font-weight: 600; text-transform: uppercase; }
.empty-state { text-align: center; padding: 60px; color: #888; letter-spacing: 1px; background: #f9f9f9; }

.summary-section { flex: 1; }
.summary-box { border: 1px solid #ced4da; padding: 30px; background: #ffffff; box-shadow: 0 4px 15px rgba(0,0,0,0.02); }
.summary-row { display: flex; justify-content: space-between; margin-bottom: 15px; font-size: 1rem; font-weight: 600; color: #333; }
.discount-row { color: #d93025; }
.total-row { font-size: 1.6rem; font-weight: 800; margin-top: 20px; margin-bottom: 30px; color: #000; border-top: 1px dashed #ccc; padding-top: 20px; }

.black-btn { background: #000; color: #fff; border: none; font-weight: 700; cursor: pointer; transition: 0.3s; }
.black-btn:hover { background: #333; }

button { cursor: pointer; transition: all 0.3s; font-family: 'Inter', sans-serif; text-transform: uppercase; letter-spacing: 1px; font-weight: 600; }
.remove-btn { background: transparent; border: none; color: #d93025; font-size: 1.2rem; cursor: pointer; }
.remove-btn:hover { color: #000; transform: scale(1.2); }

.discount-btn { width: 100%; padding: 18px; border: 2px solid #000; background: #ffffff; color: #000; margin-bottom: 15px; }
.discount-btn:hover:not(:disabled) { background: #f0f0f0; }
.discount-btn:disabled { border-color: #ccc; color: #ccc; cursor: not-allowed; }

.checkout-btn { width: 100%; padding: 22px; border: none; background: #000; color: #fff; font-size: 1.1rem; }
.checkout-btn:hover:not(:disabled) { background: #333; box-shadow: 0 4px 10px rgba(0,0,0,0.2); }
.checkout-btn:disabled { background: #e2e6ea; color: #a0a5ab; cursor: not-allowed; }

.modal-overlay { position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; background: rgba(0,0,0,0.7); display: flex; justify-content: center; align-items: center; z-index: 9999; backdrop-filter: blur(3px); }
.modal-content { background: #ffffff; padding: 40px; width: 500px; border: none; text-align: center; box-shadow: 0 10px 40px rgba(0,0,0,0.3); }
.close-modal-btn { background: transparent; border: none; font-size: 1.5rem; color: #000; cursor: pointer; }
.close-modal-btn:hover { color: #555; }

.payment-methods { display: flex; gap: 15px; margin-bottom: 20px; }
.pay-btn { flex: 1 !important; padding: 15px !important; border: 2px solid #ced4da !important; background-color: #ffffff !important; color: #000000 !important; font-size: 0.9rem !important; font-weight: 700 !important; transition: all 0.3s !important; cursor: pointer !important; }
.pay-btn:hover { border-color: #000000 !important; background-color: #f4f6f8 !important; }
.pay-btn.selected { border: 2px solid #000000 !important; background-color: #000000 !important; color: #ffffff !important; font-weight: 800 !important; box-shadow: 0 4px 10px rgba(0,0,0,0.2) !important; }

.installment-section { margin-bottom: 30px; border-top: 1px dashed #ccc; padding-top: 20px; }
.section-subtitle { font-size: 0.85rem; color: #555; margin-bottom: 15px; font-weight: 700; letter-spacing: 1px; }
.installment-btn { padding: 15px !important; display: flex; flex-direction: column; align-items: center; gap: 5px; }
.price-badge { font-size: 1.2rem; font-weight: 900; color: #28a745; margin-top: 5px; }
.selected .price-badge { color: #ffffff; }

.modal-total { font-size: 1.3rem; font-weight: 800; margin-bottom: 30px; padding: 20px; background: #f4f6f8; color: #000; border: 1px dashed #ced4da; transition: all 0.3s; }
.modal-actions { display: flex; gap: 20px; }
.cancel-btn { flex: 1; padding: 15px; border: 2px solid #000; background: #ffffff; color: #000; }
.cancel-btn:hover { background: #f4f6f8; }
.confirm-btn { flex: 1; padding: 15px; border: none; background: #000; color: #fff; }
.confirm-btn:disabled { background: #e2e6ea; color: #a0a5ab; cursor: not-allowed; }
</style>