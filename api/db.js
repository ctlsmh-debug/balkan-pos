// Supabase (PostgreSQL) baglanti katmani
const { Pool } = require('pg');

// DATABASE_URL Vercel ortam degiskeninden gelir (Supabase connection string).
// Supabase'in "Connection Pooling" (port 6543) URL'sini kullanin - serverless icin sarttir.
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: { rejectUnauthorized: false },
  max: 1, // serverless: her fonksiyon az baglanti tutmali
});

// Yardimci: tek satir / cok satir / calistir
async function all(text, params = []) {
  const r = await pool.query(text, params);
  return r.rows;
}
async function get(text, params = []) {
  const r = await pool.query(text, params);
  return r.rows[0] || null;
}
async function run(text, params = []) {
  const r = await pool.query(text, params);
  return r;
}
// Transaction icin tek client al
async function withTx(fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (e) {
    await client.query('ROLLBACK');
    throw e;
  } finally {
    client.release();
  }
}

module.exports = { pool, all, get, run, withTx };
