<template>
  <div class="definitions-container">
    <h2 class="section-title">SİSTEM TANIMLAMALARI</h2>
    <div class="def-grid">
      
      <div class="def-card">
        <h3>MARKALAR</h3>
        <div class="input-row">
          <input v-model="newBrand" @keyup.enter="addBrand" type="text" placeholder="Yeni Marka Adı..." />
          <button @click="addBrand" class="black-btn">EKLE</button>
        </div>
        <ul class="def-list">
          <li v-for="brand in brands" :key="brand.id">
            {{ brand.name }}
            <button @click="deleteBrand(brand.id)" class="del-btn">✕</button>
          </li>
        </ul>
      </div>

      <div class="def-card">
        <h3>KATEGORİLER</h3>
        <div class="input-row">
          <input v-model="newCategory" @keyup.enter="addCategory" type="text" placeholder="Yeni Kategori Adı..." />
          <button @click="addCategory" class="black-btn">EKLE</button>
        </div>
        <ul class="def-list">
          <li v-for="category in categories" :key="category.id">
            {{ category.name }}
            <button @click="deleteCategory(category.id)" class="del-btn">✕</button>
          </li>
        </ul>
      </div>

      <div class="def-card">
        <h3>RENKLER</h3>
        <div class="input-row">
          <input v-model="newColor" @keyup.enter="addColor" type="text" placeholder="Yeni Renk Adı..." />
          <button @click="addColor" class="black-btn">EKLE</button>
        </div>
        <ul class="def-list">
          <li v-for="color in colors" :key="color.id">
            {{ color.name }}
            <button @click="deleteColor(color.id)" class="del-btn">✕</button>
          </li>
        </ul>
      </div>

    </div>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue';

const brands = ref([]); const newBrand = ref('');
const categories = ref([]); const newCategory = ref('');
const colors = ref([]); const newColor = ref('');

// Hata yakalama garantili veri çekme (Biri çökse bile diğeri çalışır)
const fetchData = async () => {
  try {
    const bRes = await fetch('/api/brands');
    if (bRes.ok) brands.value = await bRes.json();
  } catch (e) { console.error("Markalar alınamadı"); }

  try {
    const cRes = await fetch('/api/categories');
    if (cRes.ok) categories.value = await cRes.json();
  } catch (e) { console.error("Kategoriler alınamadı"); }

  try {
    const colRes = await fetch('/api/colors');
    if (colRes.ok) colors.value = await colRes.json();
  } catch (e) { console.error("Renkler alınamadı"); }
};

// MARKALAR
const addBrand = async () => { 
  if(!newBrand.value) return; 
  try {
    const res = await fetch('/api/brands', { method: 'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({name: newBrand.value.trim()})}); 
    const data = await res.json();
    if(data.success) {
      newBrand.value=''; 
      fetchData(); 
    } else {
      alert(`"${newBrand.value}" eklenemedi! (Sistemde zaten kayıtlı olabilir)`);
    }
  } catch (e) { alert("Sunucu ile iletişim kurulamadı!"); }
};
const deleteBrand = async (id) => { 
  if(!confirm("Silmek istediğinize emin misiniz?")) return; 
  await fetch(`/api/brands/${id}`, { method: 'DELETE'}); 
  fetchData(); 
};

// KATEGORİLER
const addCategory = async () => { 
  if(!newCategory.value) return; 
  try {
    const res = await fetch('/api/categories', { method: 'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({name: newCategory.value.trim()})}); 
    const data = await res.json();
    if(data.success) {
      newCategory.value=''; 
      fetchData(); 
    } else {
      alert(`"${newCategory.value}" eklenemedi! (Sistemde zaten kayıtlı olabilir)`);
    }
  } catch (e) { alert("Sunucu ile iletişim kurulamadı!"); }
};
const deleteCategory = async (id) => { 
  if(!confirm("Silmek istediğinize emin misiniz?")) return; 
  await fetch(`/api/categories/${id}`, { method: 'DELETE'}); 
  fetchData(); 
};

// RENKLER
const addColor = async () => { 
  if(!newColor.value) return; 
  try {
    const res = await fetch('/api/colors', { method: 'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({name: newColor.value.trim()})}); 
    const data = await res.json();
    if(data.success) {
      newColor.value=''; 
      fetchData(); 
    } else {
      alert(`"${newColor.value}" eklenemedi! (Sistemde zaten kayıtlı olabilir)`);
    }
  } catch (e) { alert("Sunucu ile iletişim kurulamadı!"); }
};
const deleteColor = async (id) => { 
  if(!confirm("Silmek istediğinize emin misiniz?")) return; 
  await fetch(`/api/colors/${id}`, { method: 'DELETE'}); 
  fetchData(); 
};

onMounted(() => {
  fetchData();
});
</script>

<style scoped>
.definitions-container { width: 100%; padding-bottom: 50px; }
.section-title { font-family: 'Playfair Display', serif; color: #000; font-size: 1.25rem; margin-bottom: 30px; font-weight: 600; text-transform: uppercase; }
.def-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 30px; }
.def-card { background: #fff; border: 1px solid #000; padding: 25px; }
h3 { font-size: 0.9rem; font-weight: 800; margin-bottom: 20px; border-bottom: 2px solid #000; padding-bottom: 10px; color: #000; text-transform: uppercase; }
.input-row { display: flex; gap: 10px; margin-bottom: 20px; }
input { flex: 1; padding: 10px; border: 1px solid #ccc; font-weight: 600; outline: none; }
input:focus { border-color: #000; }
.black-btn { background: #000; color: #fff; border: none; padding: 0 15px; font-weight: 700; cursor: pointer; transition: 0.2s;}
.black-btn:hover { background: #333; }
.def-list { list-style: none; padding: 0; margin: 0; max-height: 400px; overflow-y: auto; }
.def-list li { display: flex; justify-content: space-between; align-items: center; padding: 12px 10px; border-bottom: 1px solid #f0f0f0; font-size: 0.85rem; font-weight: 600; }
.del-btn { background: none; border: none; color: #d93025; font-weight: 900; cursor: pointer; padding: 5px; }
</style>