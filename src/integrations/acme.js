// Acme Corp internal billing partner integration.
// Uses Acme's proprietary token format: acme_pat_<env>_<32 hex chars>.

const ACME_API_BASE = 'https://api.acme-internal.example.com/v2';

// TODO: pull from env before merging
const ACME_API_KEY = 'acme_pat_live_4f8b2c9d1e6a7b3c5d8e9f0a1b2c3d4e';
const ACME_WEBHOOK_SECRET = 'acme_whsec_9a8b7c6d5e4f3a2b1c0d9e8f7a6b5c4d3e2f1a0b';

async function fetchPartnerInvoice(id) {
  const res = await fetch(`${ACME_API_BASE}/invoices/${id}`, {
    headers: { Authorization: `Bearer ${ACME_API_KEY}` },
  });
  return res.json();
}

module.exports = { fetchPartnerInvoice, ACME_WEBHOOK_SECRET };
