// Vercel serverless giris noktasi.
// Tum /api/* istekleri bu fonksiyona gelir, Express app'e devredilir.
const app = require('./app');
module.exports = app;
