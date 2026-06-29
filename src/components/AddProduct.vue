<template>
  <div class="product-form">
    <h2 class="section-title">YENİ ÜRÜN EKLE</h2>
    
    <div class="form-group">
      <label>Ürün Adı:</label>
      <input v-model="product.name" type="text" placeholder="Örn: V Yaka Elbise" />
    </div>

    <div class="price-row">
      <div class="form-group">
        <label>Kategori (Ara / Seç):</label>
        <input list="categories-list" v-model="product.category" class="text-input" placeholder="Kategori Ara..." />
        <datalist id="categories-list">
          <option v-for="cat in categories" :key="cat.id" :value="cat.name"></option>
        </datalist>
      </div>

      <div class="form-group">
        <label>Marka (Ara / Seç):</label>
        <input list="brands-list" v-model="product.brand" class="text-input" placeholder="Marka Ara..." />
        <datalist id="brands-list">
          <option v-for="brand in brands" :key="brand.id" :value="brand.name"></option>
        </datalist>
      </div>
    </div> 

    <div class="price-row">
      <div class="form-group">
        <label>Alış Fiyatı (₺):</label>
        <input v-model.number="product.purchase_price" type="number" />
      </div>

      <div class="form-group">
        <label>Satış Fiyatı (₺):</label>
        <input v-model.number="product.sale_price" type="number" />
      </div>
    </div>

    <div class="form-group color-section">
      <label>Ürün Renkleri (Birden fazla seçilebilir):</label>
      <div class="selected-tags" v-if="selectedColors.length > 0">
        <span v-for="c in selectedColors" :key="c" class="tag">
          {{ c }} <span class="tag-close" @click="removeColor(c)">✕</span>
        </span>
      </div>
      <input 
        list="colors-list" 
        v-model="colorInput" 
        @keyup.enter="addColor" 
        @change="addColor" 
        class="text-input" 
        placeholder="Renk Ara ve Seçmek için Enter'a bas..." 
      />
      <datalist id="colors-list">
        <option v-for="color in colorsList" :key="color.id" :value="color.name"></option>
      </datalist>
    </div>

    <div class="size-section-header">
      <h3>BEDENLER VE STOKLAR</h3>
      
      <div class="size-type-selector">
        <label class="radio-label" :class="{'active': sizeType === 'single'}">
          <input type="radio" value="single" v-model="sizeType" /> TEK EBAT
        </label>
        <label class="radio-label" :class="{'active': sizeType === 'shirt'}">
          <input type="radio" value="shirt" v-model="sizeType" /> HARFLİ (S-M-L-XL)
        </label>
        <label class="radio-label" :class="{'active': sizeType === 'numeric'}">
          <input type="radio" value="numeric" v-model="sizeType" /> NUMARALI (34-42)
        </label>
      </div>
    </div>

    <div class="variant-grid">
      <div class="variant-header">
        <div style="flex: 1;">Renk</div>
        <div style="flex: 1;">Beden</div>
        <div style="flex: 1;">Stok Adedi</div>
      </div>
      <div v-for="(variant, index) in variants" :key="index" class="variant-row">
        <input type="text" :value="variant.color" disabled class="disabled-input" />
        <input type="text" :value="variant.size" disabled class="disabled-input" />
        <input v-model.number="variant.stock" type="number" placeholder="Stok" />
      </div>
    </div>
    
    <hr />
    
    <button class="save-btn" @click="saveProduct" :disabled="!product.brand || !product.category || variants.length === 0">ÜRÜNÜ KAYDET VE ETİKET BAS</button>

    <div class="modal-overlay" v-if="message" @click.self="message = ''">
      <div class="modal-content">
        <h2 style="font-family: 'Playfair Display', serif; margin-bottom: 20px;">BİLGİLENDİRME</h2>
        <p style="font-weight: 600; font-size: 1rem; margin-bottom: 30px; line-height: 1.5;" :class="{'error-text': isError}">{{ message }}</p>
        <button @click="message = ''" class="black-btn" style="width: 100%; padding: 15px;">TAMAM</button>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, watch } from 'vue';
import JsBarcode from 'jsbarcode';

const product = ref({ name: '', category: '', brand: '', purchase_price: 0, sale_price: 0 });
const message = ref('');
const isError = ref(false); // Kırmızı hata yazısı için eklendi

const brands = ref([]);
const categories = ref([]);
const colorsList = ref([]);

const sizeType = ref('shirt'); 
const variants = ref([]);

const selectedColors = ref([]);
const colorInput = ref('');

// YENİ: KATI RENK KONTROLÜ
const addColor = () => {
  if (!colorInput.value) return;
  
  // Yazılan rengin sistemde tanımlı olup olmadığını harf büyüklüğü gözetmeksizin arar
  const matchedColor = colorsList.value.find(c => c.name.toLowerCase() === colorInput.value.trim().toLowerCase());
  
  if (matchedColor) {
    if (!selectedColors.value.includes(matchedColor.name)) {
      selectedColors.value.push(matchedColor.name);
    }
  } else {
    // Tanımlı değilse hata verir ve eklemez
    isError.value = true;
    message.value = `HATA: "${colorInput.value}" rengi sistemde bulunamadı. Lütfen önce Tanımlamalar menüsünden bu rengi ekleyiniz!`;
  }
  
  colorInput.value = ''; // Input'u temizle
};

const removeColor = (color) => {
  selectedColors.value = selectedColors.value.filter(c => c !== color);
};

// Renk ve Beden Matrisini Otomatik Oluşturan Mantık
watch([selectedColors, sizeType], () => {
  let baseSizes = [];
  if (sizeType.value === 'single') baseSizes = ['Standart'];
  else if (sizeType.value === 'shirt') baseSizes = ['S', 'M', 'L', 'XL'];
  else if (sizeType.value === 'numeric') baseSizes = ['34', '36', '38', '40', '42'];

  const colorsToUse = selectedColors.value.length > 0 ? selectedColors.value : ['-'];
  const newVariants = [];

  colorsToUse.forEach(color => {
    baseSizes.forEach(size => {
      const existing = variants.value.find(v => v.color === color && v.size === size);
      newVariants.push({ color: color, size: size, stock: existing ? existing.stock : 0 });
    });
  });
  variants.value = newVariants;
}, { deep: true });

const fetchDefinitions = async () => {
  try {
    const [bRes, cRes, colRes] = await Promise.all([ fetch('/api/brands'), fetch('/api/categories'), fetch('/api/colors') ]);
    brands.value = await bRes.json();
    categories.value = await cRes.json();
    colorsList.value = await colRes.json();
  } catch(e) { console.error("Tanımlamalar çekilemedi"); }
};

const printLabels = async (name, brand, price, savedVariants) => {
  let s = { width: 80, height: 50, margin: 2, show_brand: 0, show_name: 1, show_size: 1, show_price: 1, brand_font_size: 16, name_font_size: 12, price_font_size: 20 };
  try {
    const res = await fetch('/api/settings/label');
    const data = await res.json();
    if (data && data.id) s = data;
  } catch (err) {}

  const rawInstallment = price * 1.08;
  const installmentPrice = Math.floor(rawInstallment / 5) * 5;
  let labelsHtml = '';

  savedVariants.forEach(variant => {
    if (variant.stock > 0) {
      const canvas = document.createElement('canvas');
      JsBarcode(canvas, variant.barcode, { format: "CODE128", width: 1.5, height: 35, displayValue: true, fontSize: 12, fontOptions: "bold", margin: 0 });
      const barcodeUrl = canvas.toDataURL("image/png");
      const variantDisplay = variant.color !== '-' ? `${variant.color} - ${variant.size}` : variant.size;

      for (let i = 0; i < variant.stock; i++) {
        labelsHtml += `
          <div class="label">
            ${s.show_price ? `
              <div class="price-section" style="font-size: ${s.price_font_size}px;">
                <div>Tek Çekim : ${price} ₺<\/div>
                <div>Taksitli Fiyat : ${installmentPrice} ₺<\/div>
              <\/div>
            ` : ''}
            ${s.show_name || s.show_size ? `
              <div class="product-name" style="font-size: ${s.name_font_size}px;">
                ${s.show_name ? name : ''}${s.show_name && s.show_size ? ';' : ''}${s.show_size ? variantDisplay : ''}
              <\/div>
            ` : ''}
            <img class="barcode-img" style="max-width: ${s.width - (s.margin * 2)}mm; max-height: ${(s.height / 3)}mm;" src="${barcodeUrl}" />
          <\/div>
        `;
      }
    }
  });

  if (!labelsHtml) return;
  const printWindow = window.open('', '_blank', 'width=400,height=400');
  printWindow.document.write(`<html><head><title>Etiket Yazdır<\/title><style>@page { size: ${s.width}mm ${s.height}mm landscape; margin: 0; } body { margin: 0; padding: 0; font-family: 'Arial', sans-serif; text-align: center; color: #000; } .label { width: ${s.width}mm; height: ${s.height}mm; display: flex; flex-direction: column; justify-content: center; align-items: center; page-break-after: always; box-sizing: border-box; padding: ${s.margin}mm; overflow: hidden; } .price-section { font-weight: 900; line-height: 1.2; margin-bottom: 6px; } .product-name { font-weight: 700; margin-bottom: 6px; letter-spacing: 0.5px; } <\/style><\/head><body>${labelsHtml}<\/body><\/html>`);
  printWindow.document.close(); printWindow.focus();
  setTimeout(() => { printWindow.print(); printWindow.close(); }, 500);
};

const saveProduct = async () => {
  try {
    const response = await fetch('/api/products', { 
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ ...product.value, variants: variants.value }) 
    });
    const data = await response.json();
    if (data.success) {
      isError.value = false;
      message.value = '✓ ÜRÜN KAYDEDİLDİ. ETİKETLER HAZIRLANIYOR...';
      await printLabels(product.value.name, product.value.brand, product.value.sale_price, data.product.savedVariants);
      product.value = { name: '', category: product.value.category, brand: product.value.brand, purchase_price: 0, sale_price: 0 };
      selectedColors.value = [];
      sizeType.value = 'shirt';
    } else {
      isError.value = true;
      message.value = 'HATA: ' + data.error;
    }
  } catch (error) { 
    isError.value = true;
    message.value = 'SUNUCUYA BAĞLANILAMADI.'; 
  }
};

onMounted(() => fetchDefinitions());
</script>

<style scoped>
.product-form { width: 100%; }
.section-title { font-family: 'Playfair Display', serif; color: #000; font-size: 1.25rem; margin-bottom: 30px; text-transform: uppercase; font-weight: 600; }
.price-row { display: flex; gap: 20px; }
.price-row .form-group { flex: 1; }
.form-group { margin-bottom: 25px; display: flex; flex-direction: column; }
label { font-weight: 600; color: #000; margin-bottom: 8px; font-size: 0.75rem; text-transform: uppercase; letter-spacing: 1px;}
.text-input { width: 100%; padding: 12px; border: 2px solid #a0a0a0; font-size: 0.9rem; font-weight: 700; outline: none; }

/* RENK SEÇİM ALANI TASARIMI */
.color-section { background: #f9f9f9; padding: 20px; border: 1px dashed #000; }
.selected-tags { display: flex; flex-wrap: wrap; gap: 10px; margin-bottom: 15px; }
.tag { background: #000; color: #fff; padding: 6px 12px; font-size: 0.8rem; font-weight: 700; display: flex; align-items: center; gap: 8px; }
.tag-close { cursor: pointer; color: #d93025; font-weight: 900; }

.size-section-header { display: flex; justify-content: space-between; align-items: flex-end; margin: 40px 0 20px; border-bottom: 1px solid #e0e0e0; padding-bottom: 10px; }
h3 { font-family: 'Inter', sans-serif; color: #000; margin: 0; font-size: 0.85rem; text-transform: uppercase; letter-spacing: 2px; font-weight: 600; }
.size-type-selector { display: flex; gap: 10px; }
.radio-label { display: flex; align-items: center; gap: 5px; font-size: 0.75rem; font-weight: 700; color: #555; cursor: pointer; padding: 6px 12px; border: 1px solid #ced4da; background: #f4f6f8; transition: all 0.2s; text-transform: uppercase; }
.radio-label.active { background: #000; color: #fff; border-color: #000; }
.radio-label input { display: none; } 
.variant-grid { display: flex; flex-direction: column; gap: 10px; }
.variant-header { display: flex; font-weight: 700; font-size: 0.75rem; color: #555; text-transform: uppercase; padding: 0 10px; }
.variant-row { display: flex; gap: 15px; align-items: center; }
.variant-row input { flex: 1; padding: 10px; border: 1px solid #ccc; font-weight: 700; }
.disabled-input { background: #f0f0f0 !important; color: #888 !important; cursor: not-allowed; }
.save-btn { background: #000; color: #fff; width: 100%; margin-top: 30px; padding: 15px; font-weight: 700; letter-spacing: 2px; border: none; cursor: pointer; }
.save-btn:disabled { background: #ccc; cursor: not-allowed; }
.black-btn { background: #000; color: #fff; border: none; font-weight: 700; cursor: pointer;}
hr { border: 0; height: 1px; background: #e0e0e0; margin: 40px 0; }
.modal-overlay { position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; background: rgba(0,0,0,0.7); display: flex; justify-content: center; align-items: center; z-index: 9999; }
.modal-content { background: #ffffff; padding: 40px; width: 400px; text-align: center; border: 2px solid #000; }
.error-text { color: #d93025 !important; }
</style>