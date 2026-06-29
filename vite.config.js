import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig({
  plugins: [vue()],
  server: {
    open: true, // Sunucu başladığında tarayıcıyı otomatik açar
    port: 5173  // Sabit port
  }
})