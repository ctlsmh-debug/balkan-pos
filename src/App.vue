<template>
  <div class="login-screen" v-if="!isAuthenticated">
    <div class="login-card">
      <img src="/1000194376.jpg" alt="AURA" class="login-logo" />
      <h2 class="login-title">AURA YÖNETİM PANELİ</h2>
      <p class="login-subtitle">Lütfen yetkili parolasını giriniz.</p>

      <input
        v-model="password"
        type="password"
        class="scanner-input login-input"
        placeholder="••••••••"
        @keyup.enter="login"
        autofocus
      />
      <button class="black-btn login-btn" @click="login">GİRİŞ YAP</button>
      <p v-if="loginError" class="error-msg">Hatalı parola! Lütfen tekrar deneyin.</p>
    </div>
  </div>

  <div class="app-layout" v-else>
    
    <div class="mobile-overlay" v-if="isMobileMenuOpen" @click="isMobileMenuOpen = false"></div>

    <aside class="sidebar" :class="{'sidebar-open': isMobileMenuOpen}">
      <div class="brand">
        <img src="/1000194376.jpg" alt="AURA" class="brand-logo" />
      </div>
      <nav class="menu">
        <a href="#" class="menu-item mobile-pos-btn" :class="{ active: activeTab === 'mobilePos' }" @click.prevent="changeTab('mobilePos')">📱 Mobil Satış</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'pos' }" @click.prevent="changeTab('pos')">Satış Ekranı (PC)</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'addProduct' }" @click.prevent="changeTab('addProduct')">Ürün Yönetimi</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'inventory' }" @click.prevent="changeTab('inventory')">Envanter</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'inventoryCount' }" @click.prevent="changeTab('inventoryCount')">Envanter Sayım</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'orders' }" @click.prevent="changeTab('orders')">Siparişler & İade</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'reports' }" @click.prevent="changeTab('reports')">Raporlar</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'definitions' }" @click.prevent="changeTab('definitions')">Tanımlamalar</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'accounting' }" @click.prevent="openAccounting">Muhasebe</a>
        <a href="#" class="menu-item" :class="{ active: activeTab === 'systemLogs' }" @click.prevent="openLogs">⚙️ Sistem Logları</a>
      </nav>
      <div class="sidebar-footer">
        <a href="#" class="menu-item" @click.prevent="logout" style="color: #d93025;">Çıkış Yap</a>
      </div>
    </aside>

    <div class="main-wrapper">
      <header class="topbar">
        <div style="display: flex; align-items: center; gap: 15px;">
          <button class="hamburger-btn" @click="isMobileMenuOpen = true">☰</button>
          <h1 class="page-title">{{ pageTitle }}</h1>
        </div>
        <div class="user-profile">
          <span class="user-name">PATRON</span>
        </div>
      </header>

      <main class="content" :class="{'no-padding': activeTab === 'mobilePos'}">
        <div class="content-frame" :class="{'no-padding-frame': activeTab === 'mobilePos'}">
          <AddProduct v-if="activeTab === 'addProduct'" />
          <Inventory v-if="activeTab === 'inventory'" />
          <InventoryCount v-if="activeTab === 'inventoryCount'" /> 
          <PosScreen v-if="activeTab === 'pos'" />
          <MobilePos v-if="activeTab === 'mobilePos'" />
          <Orders v-if="activeTab === 'orders'" />
          <Reports v-if="activeTab === 'reports'" />
          <Definitions v-if="activeTab === 'definitions'" />
          <Accounting v-if="activeTab === 'accounting'" />
          <SystemLogs v-if="activeTab === 'systemLogs'" />
        </div>
      </main>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue';
import AddProduct from './components/AddProduct.vue';
import Inventory from './components/Inventory.vue';
import Reports from './components/Reports.vue';
import PosScreen from './components/PosScreen.vue';
import MobilePos from './components/MobilePos.vue';
import Orders from './components/Orders.vue';
import Definitions from './components/Definitions.vue';
import Accounting from './components/Accounting.vue';
import InventoryCount from './components/InventoryCount.vue';
import SystemLogs from './components/SystemLogs.vue';

const isAuthenticated = ref(false);
const password = ref('');
const loginError = ref(false);
const isMobileMenuOpen = ref(false);

onMounted(() => {
  if (localStorage.getItem('aura_logged_in') === 'true') isAuthenticated.value = true;
});

const login = () => {
  if (password.value === 'Patron123') { 
    isAuthenticated.value = true;
    loginError.value = false;
    localStorage.setItem('aura_logged_in', 'true');
  } else {
    loginError.value = true;
    password.value = '';
  }
};

const logout = () => {
  isAuthenticated.value = false;
  localStorage.removeItem('aura_logged_in');
  password.value = '';
};

const activeTab = ref('pos'); // PC'den girişi varsayılan yaptık

const changeTab = (tab) => {
  activeTab.value = tab;
  isMobileMenuOpen.value = false; 
};

const pageTitles = {
  addProduct: 'ÜRÜN YÖNETİMİ', inventory: 'ENVANTER', inventoryCount: 'ENVANTER SAYIM',
  pos: 'SATIŞ EKRANI', mobilePos: 'MOBİL SATIŞ (KAMERA)', orders: 'SİPARİŞLER & İADE', reports: 'RAPORLAR',
  definitions: 'TANIMLAMALAR', accounting: 'MUHASEBE & FİNANS', systemLogs: 'SİSTEM LOGLARI & DENETİM'
};
const pageTitle = computed(() => pageTitles[activeTab.value] || '');

const isAccountingAuth = ref(false);
const openAccounting = () => {
  if (isAccountingAuth.value) {
    changeTab('accounting');
  } else {
    const pass = prompt("Muhasebe Bölümü İçin Özel Şifre Giriniz:");
    if (pass === 'Angel_123') { 
      isAccountingAuth.value = true;
      changeTab('accounting');
    } else {
      alert("Hatalı Muhasebe Şifresi!");
    }
  }
};
const isLogsAuth = ref(false);
const openLogs = () => {
  if (isLogsAuth.value) {
    changeTab('systemLogs');
  } else {
    const pass = prompt("Sistem Logları Bölümü İçin Özel Yetkili Şifresi Giriniz:");
    if (pass === 'Patron123') { 
      isLogsAuth.value = true;
      changeTab('systemLogs');
    } else {
      alert("Yetkisiz Giriş Tehlikesi! Parola Hatalı.");
    }
  }
};
</script>

<style>
@import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&family=Playfair+Display:wght@400;600;700&display=swap');

#app { max-width: 100vw !important; width: 100vw !important; height: 100vh !important; margin: 0 !important; padding: 0 !important; text-align: left !important; background-color: #f4f6f8; }
* { margin: 0; padding: 0; box-sizing: border-box; font-family: 'Inter', sans-serif; border-radius: 0 !important; }
html, body { width: 100vw; height: 100vh; background-color: #f4f6f8; color: #000000; overflow-x: hidden; margin: 0; padding: 0; }

.login-screen { position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; background-color: #eef2f5; display: flex; justify-content: center; align-items: center; z-index: 100000; }
.login-card { background: #ffffff; padding: 50px 40px; width: 90%; max-width: 450px; text-align: center; border: 2px solid #000; box-shadow: 0 20px 50px rgba(0,0,0,0.1); }
.login-logo { width: 140px; margin-bottom: 25px; }
.login-title { font-family: 'Playfair Display', serif; font-size: 1.4rem; color: #000; margin-bottom: 10px; letter-spacing: 1px; font-weight: 700; }
.login-subtitle { font-size: 0.9rem; color: #555; margin-bottom: 30px; font-weight: 600; }
.login-input { margin-bottom: 20px !important; width: 100%; text-align: center; font-size: 1.5rem !important; letter-spacing: 5px !important; padding: 15px !important; }
.login-btn { width: 100%; padding: 18px !important; font-size: 1rem; letter-spacing: 2px; }
.error-msg { color: #d93025; font-weight: 700; margin-top: 20px; font-size: 0.9rem; }
.black-btn { background: #000; color: #fff; border: none; font-weight: 700; cursor: pointer; transition: 0.3s; }
.black-btn:hover { background: #333; }

.app-layout { display: flex; width: 100%; height: 100vh; overflow: hidden; position: relative; }

/* SOL MENÜ - GÜNCELLENEN ESTETİK VE BOYUTLAR */
.sidebar { width: 260px; flex-shrink: 0; background-color: #ffffff; border-right: 1px solid #e0e0e0; display: flex; flex-direction: column; z-index: 1000; height: 100vh; transition: transform 0.3s ease; }
.brand { padding: 25px 0; text-align: center; border-bottom: 1px solid #e0e0e0; display: flex; justify-content: center; align-items: center; }
.brand-logo { width: 110px; height: auto; object-fit: contain; }
.menu { flex: 1; padding: 10px 0; display: flex; flex-direction: column; overflow-y: auto; overflow-x: hidden; }

/* Scrollbar Gizleme/İnceltme */
.menu::-webkit-scrollbar { width: 4px; }
.menu::-webkit-scrollbar-track { background: transparent; }
.menu::-webkit-scrollbar-thumb { background: #ddd; border-radius: 4px; }

.menu-item { padding: 12px 25px; color: #555555; text-decoration: none; font-size: 0.78rem; font-weight: 700; letter-spacing: 0.5px; text-transform: uppercase; transition: all 0.3s ease; }
.menu-item:hover { color: #000000; background-color: #f9f9f9; }
.menu-item.active { color: #ffffff; background-color: #000000; }
.mobile-pos-btn { color: #1e8e3e; font-weight: 800; border-bottom: 1px dashed #e0e0e0;}
.sidebar-footer { padding: 12px 0; border-top: 1px solid #e0e0e0; }

.main-wrapper { flex-grow: 1; display: flex; flex-direction: column; width: calc(100vw - 260px); background-color: #f4f6f8; transition: width 0.3s; }
.topbar { height: 70px; flex-shrink: 0; background-color: #ffffff; border-bottom: 1px solid #e0e0e0; display: flex; align-items: center; justify-content: space-between; padding: 0 40px; }
.page-title { font-family: 'Playfair Display', serif; font-size: 1.2rem; font-weight: 600; letter-spacing: 1.5px; color: #000000; margin: 0;}
.user-name { font-size: 0.8rem; font-weight: 600; letter-spacing: 1px; text-transform: uppercase; color: #000000; }
.content { flex-grow: 1; padding: 30px; overflow-y: auto; width: 100%; }
.content-frame { background: #ffffff; border: 1px solid #e0e0e0; padding: 40px; width: 100%; min-height: 100%; box-shadow: 0 4px 20px rgba(0,0,0,0.02); }

.no-padding { padding: 0 !important; }
.no-padding-frame { padding: 0 !important; border: none !important; box-shadow: none !important; background: transparent !important;}

.hamburger-btn { display: none; background: transparent; border: none; font-size: 1.8rem; font-weight: 800; cursor: pointer; color: #000; padding-right: 10px;}
.mobile-overlay { display: none; }

/* GLOBAL INPUTLAR */
input, select, .select-input, .scanner-input, input[type="text"], input[type="number"], input[type="date"] { background-color: #ffffff !important; color: #000000 !important; border: 2px solid #a0a0a0 !important; font-weight: 700 !important; font-size: 0.95rem !important; padding: 12px 15px !important; outline: none !important; transition: all 0.3s ease !important; }
input:focus, select:focus, .scanner-input:focus { border-color: #000000 !important; box-shadow: 0 4px 12px rgba(0,0,0,0.08) !important; }
input::placeholder { color: #888888 !important; font-weight: 500 !important; }

/* TELEFON EKRANLARI İÇİN MEDİA SORGUSU */
@media (max-width: 768px) {
  .sidebar { position: fixed; left: 0; top: 0; transform: translateX(-100%); height: 100vh; }
  .sidebar-open { transform: translateX(0); box-shadow: 10px 0 30px rgba(0,0,0,0.3); }
  .main-wrapper { width: 100vw; }
  .hamburger-btn { display: block; }
  .topbar { padding: 0 20px; }
  .content { padding: 15px; }
  .content-frame { padding: 20px; }
  .page-title { font-size: 0.9rem; letter-spacing: 0px; }
  .user-profile { display: none; }
  .mobile-overlay { display: block; position: fixed; top: 0; left: 0; width: 100vw; height: 100vh; background: rgba(0,0,0,0.5); z-index: 999; }
}
</style>