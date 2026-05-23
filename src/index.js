const express = require('express');
const { Pool } = require('pg');
const config = require('./config');

const app = express();
const pool = new Pool({ connectionString: config.databaseUrl });

app.get('/health', (_req, res) => res.json({ ok: true }));

app.get('/invoices/:id', async (req, res) => {
  const { rows } = await pool.query('SELECT * FROM invoices WHERE id = $1', [req.params.id]);
  res.json(rows[0] ?? null);
});

app.listen(config.port, () => {
  console.log(`billing-api listening on :${config.port}`);
});
