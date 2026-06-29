// ============================================================
// AURA / Balkan Mahallesi - Backend (PostgreSQL / Supabase)
// Vercel serverless icin Express app olarak export edilir.
// ============================================================
const express = require('express');
const cors = require('cors');
const { all, get, run, withTx } = require('./db');

// Parola artik kodda DEGIL, ortam degiskeninde (Vercel -> Environment Variables)
const AUTH_PASSWORD = process.env.AUTH_PASSWORD || '';

const app = express();
app.use(cors());
app.use(express.json());

// Barkod uretici (orijinal mantik korundu: AU + tarih + saat + ms + index)
const generateBarcode = (index = 0) => {
  const now = new Date();
  return `AU${String(now.getDate()).padStart(2, '0')}${String(now.getMonth() + 1).padStart(2, '0')}${now.getFullYear()}${String(now.getHours()).padStart(2, '0')}${String(now.getMinutes()).padStart(2, '0')}${String(now.getSeconds()).padStart(2, '0')}${String(now.getMilliseconds()).padStart(3, '0')}${index}`;
};

const router = express.Router();

// --- TANIMLAMALAR: brands / categories / colors ---
for (const t of ['brands', 'categories', 'colors']) {
  router.get(`/${t}`, async (req, res) => {
    try { res.json(await all(`SELECT * FROM ${t} ORDER BY name ASC`)); }
    catch (e) { res.status(500).json([]); }
  });
  router.post(`/${t}`, async (req, res) => {
    try { await run(`INSERT INTO ${t} (name) VALUES ($1)`, [req.body.name]); res.json({ success: true }); }
    catch (e) { res.json({ success: false, error: e.message }); }
  });
  router.delete(`/${t}/:id`, async (req, res) => {
    try { await run(`DELETE FROM ${t} WHERE id = $1`, [req.params.id]); res.json({ success: true }); }
    catch (e) { res.json({ success: false }); }
  });
}

// --- URUN EKLEME ---
router.post('/products', async (req, res) => {
  const { name, category, brand, purchase_price, sale_price, variants } = req.body;
  try {
    const result = await withTx(async (client) => {
      const p = await client.query(
        `INSERT INTO products (name, category, brand, source, purchase_price, sale_price)
         VALUES ($1,$2,$3,$4,$5,$6) RETURNING id`,
        [name, category, brand, 'Kredi kartı', purchase_price, sale_price]
      );
      const productId = p.rows[0].id;
      const savedVariants = [];
      for (let i = 0; i < variants.length; i++) {
        const v = variants[i];
        const barcode = generateBarcode(i);
        await client.query(
          `INSERT INTO product_variants (product_id, size, color, stock, barcode)
           VALUES ($1,$2,$3,$4,$5)`,
          [productId, v.size, v.color || '-', v.stock, barcode]
        );
        savedVariants.push({ ...v, barcode });
      }
      return { savedVariants };
    });
    res.json({ success: true, product: result });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// --- ENVANTER ---
router.get('/inventory', async (req, res) => {
  try {
    res.json(await all(
      `SELECT p.id, p.name, p.brand, p.purchase_price, p.sale_price,
              pv.color, pv.size, pv.stock, pv.barcode
       FROM products p JOIN product_variants pv ON p.id = pv.product_id
       ORDER BY p.id DESC`));
  } catch (e) { res.status(500).json([]); }
});

router.put('/inventory/update', async (req, res) => {
  const { id, barcode, stock, purchase_price, sale_price } = req.body;
  try {
    const oldData = await get(
      `SELECT pv.stock, p.sale_price FROM product_variants pv
       JOIN products p ON p.id = pv.product_id WHERE pv.barcode = $1`, [barcode]);
    const oldStock = oldData ? oldData.stock : 0;
    const oldPrice = oldData ? oldData.sale_price : 0;

    await run(`UPDATE product_variants SET stock = $1 WHERE barcode = $2`, [stock, barcode]);
    await run(`UPDATE products SET purchase_price = $1, sale_price = $2 WHERE id = $3`,
      [purchase_price, sale_price, id]);

    if (oldStock !== parseInt(stock) || oldPrice !== parseFloat(sale_price)) {
      await run(`INSERT INTO system_logs (barcode, old_stock, new_stock, old_price, new_price)
                 VALUES ($1,$2,$3,$4,$5)`, [barcode, oldStock, stock, oldPrice, sale_price]);
    }
    res.json({ success: true });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

router.delete('/inventory/:barcode', async (req, res) => {
  try { await run(`DELETE FROM product_variants WHERE barcode = $1`, [req.params.barcode]); }
  catch (e) {}
  res.json({ success: true });
});

router.get('/products/barcode/:barcode', async (req, res) => {
  try {
    const row = await get(
      `SELECT p.id as product_id, p.name, p.brand, p.sale_price, p.purchase_price,
              pv.color, pv.size, pv.stock, pv.barcode
       FROM product_variants pv JOIN products p ON p.id = pv.product_id
       WHERE pv.barcode = $1`, [req.params.barcode]);
    res.json(row || { error: 'Bulunamadı' });
  } catch (e) { res.json({ error: 'Bulunamadı' }); }
});

// --- SATIS KAYDETME (atomik) ---
router.post('/sales', async (req, res) => {
  const { cart, total_price, discount_rate, payment_method } = req.body;
  try {
    const saleId = await withTx(async (client) => {
      let clearTotalPrice = total_price;
      if (payment_method && payment_method.toLowerCase().includes('taksit')) {
        clearTotalPrice = total_price / 1.08;
      }
      const s = await client.query(
        `INSERT INTO sales (total_price, discount_rate, payment_method)
         VALUES ($1,$2,$3) RETURNING id`,
        [clearTotalPrice, discount_rate, payment_method]);
      const id = s.rows[0].id;
      for (const item of cart) {
        await client.query(
          `INSERT INTO sale_items (sale_id, product_id, barcode, qty, price)
           VALUES ($1,$2,$3,$4,$5)`,
          [id, item.product_id || item.id, item.barcode, item.qty, item.sale_price]);
        await client.query(
          `UPDATE product_variants SET stock = stock - $1 WHERE barcode = $2`,
          [item.qty, item.barcode]);
      }
      return id;
    });
    res.json({ success: true, sale_id: saleId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

router.get('/sales', async (req, res) => {
  try {
    const rows = await all(
      `SELECT s.id as sale_id, s.total_price, s.discount_rate, s.payment_method,
              s.created_at as date, si.id as item_id, si.barcode, si.qty, si.price,
              p.name, pv.size, pv.color
       FROM sales s
       JOIN sale_items si ON s.id = si.sale_id
       JOIN product_variants pv ON si.barcode = pv.barcode
       JOIN products p ON pv.product_id = p.id
       ORDER BY s.id DESC`);
    const map = {};
    rows.forEach(r => {
      if (!map[r.sale_id]) map[r.sale_id] = {
        id: r.sale_id, total_price: r.total_price, discount_rate: r.discount_rate,
        payment_method: r.payment_method, date: r.date, items: []
      };
      map[r.sale_id].items.push(r);
    });
    res.json(Object.values(map));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// --- IADE ---
router.post('/sales/return-item', async (req, res) => {
  const { sale_id, item_id, barcode, qty, refund_amount } = req.body;
  try {
    await withTx(async (client) => {
      await client.query(`UPDATE product_variants SET stock = stock + $1 WHERE barcode = $2`, [qty, barcode]);
      await client.query(`DELETE FROM sale_items WHERE id = $1`, [item_id]);
      const cnt = await client.query(`SELECT COUNT(*)::int as item_count FROM sale_items WHERE sale_id = $1`, [sale_id]);
      if (cnt.rows[0].item_count === 0) {
        await client.query(`DELETE FROM sales WHERE id = $1`, [sale_id]);
      } else {
        await client.query(`UPDATE sales SET total_price = total_price - $1 WHERE id = $2`, [refund_amount, sale_id]);
      }
    });
    res.json({ success: true });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// --- DEGISIM ---
router.post('/sales/exchange', async (req, res) => {
  const { sale_id, new_cart, new_total_price, diff_payment_method, old_payment_method, diff_amount } = req.body;
  try {
    await withTx(async (client) => {
      const oldItems = (await client.query(`SELECT barcode, qty FROM sale_items WHERE sale_id = $1`, [sale_id])).rows;
      for (const i of oldItems) {
        await client.query(`UPDATE product_variants SET stock = stock + $1 WHERE barcode = $2`, [i.qty, i.barcode]);
      }
      await client.query(`DELETE FROM sale_items WHERE sale_id = $1`, [sale_id]);
      for (const i of new_cart) {
        await client.query(`INSERT INTO sale_items (sale_id, product_id, barcode, qty, price)
          VALUES ($1,$2,$3,$4,$5)`, [sale_id, i.product_id || i.id, i.barcode, i.qty, i.price || i.sale_price]);
        await client.query(`UPDATE product_variants SET stock = stock - $1 WHERE barcode = $2`, [i.qty, i.barcode]);
      }
      if (diff_payment_method) {
        await client.query(`UPDATE sales SET total_price = $1,
          payment_method = payment_method || ' + ' || $2 WHERE id = $3`,
          [new_total_price, diff_payment_method, sale_id]);
      } else {
        await client.query(`UPDATE sales SET total_price = $1 WHERE id = $2`, [new_total_price, sale_id]);
      }
      if (diff_amount < 0) {
        const method = (old_payment_method || '').toLowerCase();
        if ((method.includes('kredi kartı') || method.includes('kart')) && !method.includes('taksit')) {
          const loss = Math.abs(diff_amount) * 0.04;
          const dateStr = new Date().toISOString().split('T')[0];
          await client.query(`INSERT INTO accounting_expenses (date, person, amount, description)
            VALUES ($1,$2,$3,$4)`, [dateStr, 'Kasa', loss, `Değişim #${sale_id} İade Komisyon Farkı`]);
        }
      }
    });
    res.json({ success: true });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// --- RAPORLAR ---
router.get('/reports/source-summary', async (req, res) => {
  try {
    res.json(await all(
      `SELECT p.source, SUM(pv.stock) as total_stock,
              SUM(pv.stock * p.purchase_price) as total_cost,
              SUM(pv.stock * p.sale_price) as potential_revenue
       FROM products p JOIN product_variants pv ON p.id = pv.product_id
       GROUP BY p.source`));
  } catch (e) { res.status(500).json([]); }
});

router.get('/reports/sales-summary', async (req, res) => {
  const { startDate, endDate } = req.query;
  try {
    const rangeDetails = await all(
      `SELECT payment_method, SUM(total_price) as total FROM sales
       WHERE created_at::date >= $1 AND created_at::date <= $2
       GROUP BY payment_method`, [startDate, endDate]);
    const totals = await get(`
      SELECT
        (SELECT SUM(total_price) FROM sales WHERE created_at::date >= $1 AND created_at::date <= $2) as range_rev,
        (SELECT SUM(si.qty * p.purchase_price) FROM sales s JOIN sale_items si ON s.id = si.sale_id
           JOIN products p ON si.product_id = p.id
           WHERE s.created_at::date >= $1 AND s.created_at::date <= $2) as range_cost,
        (SELECT SUM(total_price) FROM sales WHERE created_at >= now() - interval '7 days') as week_rev,
        (SELECT SUM(si.qty * p.purchase_price) FROM sales s JOIN sale_items si ON s.id = si.sale_id
           JOIN products p ON si.product_id = p.id
           WHERE s.created_at >= now() - interval '7 days') as week_cost,
        (SELECT SUM(total_price) FROM sales WHERE to_char(created_at,'YYYY-MM') = to_char(now(),'YYYY-MM')) as month_rev,
        (SELECT SUM(si.qty * p.purchase_price) FROM sales s JOIN sale_items si ON s.id = si.sale_id
           JOIN products p ON si.product_id = p.id
           WHERE to_char(s.created_at,'YYYY-MM') = to_char(now(),'YYYY-MM')) as month_cost
    `, [startDate, endDate]);
    res.json({
      rangeDetails: rangeDetails || [],
      rangeTotal: { revenue: totals.range_rev || 0, cost: totals.range_cost || 0 },
      weeklyTotal: { revenue: totals.week_rev || 0, cost: totals.week_cost || 0 },
      monthlyTotal: { revenue: totals.month_rev || 0, cost: totals.month_cost || 0 }
    });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

router.get('/reports/best-sellers', async (req, res) => {
  try {
    res.json(await all(
      `SELECT p.name, pv.size, si.barcode, SUM(si.qty) as total_qty,
              SUM(si.qty * si.price) as total_revenue
       FROM sale_items si JOIN sales s ON si.sale_id = s.id
       JOIN product_variants pv ON si.barcode = pv.barcode
       JOIN products p ON pv.product_id = p.id
       WHERE s.created_at >= now() - interval '7 days'
       GROUP BY si.barcode, p.name, pv.size
       ORDER BY total_qty DESC LIMIT 10`));
  } catch (e) { res.status(500).json([]); }
});

router.get('/reports/category-best-sellers', async (req, res) => {
  try {
    res.json(await all(
      `SELECT p.category, SUM(si.qty) as total_qty
       FROM sale_items si JOIN sales s ON si.sale_id = s.id
       JOIN product_variants pv ON si.barcode = pv.barcode
       JOIN products p ON pv.product_id = p.id
       WHERE s.created_at >= now() - interval '7 days'
       GROUP BY p.category ORDER BY total_qty DESC LIMIT 5`));
  } catch (e) { res.status(500).json([]); }
});

// --- MUHASEBE ---
for (const t of ['expenses', 'payments']) {
  const table = `accounting_${t}`;
  router.get(`/accounting/${t}`, async (req, res) => {
    try { res.json(await all(`SELECT * FROM ${table} ORDER BY date DESC, id DESC`)); }
    catch (e) { res.status(500).json([]); }
  });
  router.post(`/accounting/${t}`, async (req, res) => {
    try {
      await run(`INSERT INTO ${table} (date, person, amount, description) VALUES ($1,$2,$3,$4)`,
        [req.body.date, req.body.person, req.body.amount, req.body.description]);
      res.json({ success: true });
    } catch (e) { res.json({ success: false }); }
  });
}
router.delete('/accounting/:type/:id', async (req, res) => {
  const table = req.params.type === 'expenses' ? 'accounting_expenses'
    : req.params.type === 'payments' ? 'accounting_payments' : null;
  if (!table) return res.json({ success: false });
  try { await run(`DELETE FROM ${table} WHERE id = $1`, [req.params.id]); } catch (e) {}
  res.json({ success: true });
});

// --- ENVANTER SAYIM ---
router.post('/inventory/count', async (req, res) => {
  const { items } = req.body;
  try {
    await withTx(async (client) => {
      const totalVariance = items.reduce((a, i) => a + i.variance, 0);
      const ic = await client.query(
        `INSERT INTO inventory_counts (total_variance, status) VALUES ($1,$2) RETURNING id`,
        [totalVariance, 'Tamamlandı']);
      const countId = ic.rows[0].id;
      for (const item of items) {
        await client.query(
          `INSERT INTO inventory_count_items (count_id, barcode, expected_qty, counted_qty, variance)
           VALUES ($1,$2,$3,$4,$5)`, [countId, item.barcode, item.expected, item.counted, item.variance]);
        await client.query(`UPDATE product_variants SET stock = $1 WHERE barcode = $2`,
          [item.counted, item.barcode]);
      }
    });
    res.json({ success: true });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

router.get('/inventory/counts', async (req, res) => {
  try { res.json(await all(`SELECT * FROM inventory_counts ORDER BY id DESC`)); }
  catch (e) { res.status(500).json([]); }
});
router.get('/inventory/counts/:id', async (req, res) => {
  try {
    res.json(await all(
      `SELECT ci.*, p.name, pv.size, pv.color FROM inventory_count_items ci
       JOIN product_variants pv ON ci.barcode = pv.barcode
       JOIN products p ON pv.product_id = p.id WHERE ci.count_id = $1`, [req.params.id]));
  } catch (e) { res.status(500).json([]); }
});

// --- ETIKET AYARLARI ---
router.get('/settings/label', async (req, res) => {
  try { res.json(await get(`SELECT * FROM label_settings WHERE id = 1`) || {}); }
  catch (e) { res.json({}); }
});

// --- SISTEM LOGLARI (sayfalama + arama) ---
router.get('/system-logs', async (req, res) => {
  const page = parseInt(req.query.page) || 1;
  const limit = 10;
  const offset = (page - 1) * limit;
  const search = req.query.search ? req.query.search.trim() : '';
  try {
    let where = '';
    let params = [];
    if (search) { where = `WHERE l.barcode ILIKE $1 OR p.name ILIKE $1`; params.push(`%${search}%`); }

    const countRow = await get(
      `SELECT COUNT(*)::int as total FROM system_logs l
       JOIN product_variants pv ON l.barcode = pv.barcode
       JOIN products p ON pv.product_id = p.id ${where}`, params);
    const totalRecords = countRow ? countRow.total : 0;
    const totalPages = Math.ceil(totalRecords / limit);

    const dataParams = [...params, limit, offset];
    const li = params.length + 1, oi = params.length + 2;
    const rows = await all(
      `SELECT l.*, p.name, pv.size, pv.color FROM system_logs l
       JOIN product_variants pv ON l.barcode = pv.barcode
       JOIN products p ON pv.product_id = p.id
       ${where} ORDER BY l.id DESC LIMIT $${li} OFFSET $${oi}`, dataParams);

    res.json({ logs: rows || [], currentPage: page, totalPages, totalRecords });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// Tum API'leri /api altinda topla
app.use('/api', router);

// API disi /api/* istekleri icin 404 (statik dosyalari Vercel servis eder)
app.use('/api', (req, res) => res.status(404).json({ error: 'API bulunamadi' }));

module.exports = app;
