import { createServer } from 'node:http';
import { openDb } from './db.js';
import { api, trustFor } from './routes/api.js';
import { pub } from './routes/public.js';
import { hooks, admin } from './routes/hooks_admin.js';
import { send } from './http.js';
import { config } from './config.js';
import { readFileSync } from 'node:fs';
const ownerDashboard = readFileSync(new URL('./web/owner.html', import.meta.url), 'utf8');

/** Builds the server. External calls (Razorpay, WhatsApp) are injectable for tests. */
export function buildApp({ db = openDb(), razorpay, wa } = {}) {
  const ctx = {
    db, trustFor,
    razorpay: razorpay ?? { createLink: async ({ amountInr }) => (config.razorpay.keyId ? createRazorpayLink(amountInr) : `https://rzp.io/l/dev-${amountInr}`) },
    wa: wa ?? { sendText: async () => ({ queued: true }) },
  };
  const routers = [api, pub, hooks, admin];
  const server = createServer(async (req, res) => {
    const path = new URL(req.url, 'http://x').pathname;
    if (path.startsWith('/api/')) {
      res.setHeader('Access-Control-Allow-Origin', '*');
      res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
      res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
      if (req.method === 'OPTIONS') { res.writeHead(204); return res.end(); }
    }
    if (path === '/owner' || path === '/owner/') return send(res, 200, ownerDashboard, 'text/html; charset=utf-8');
    const r = path.startsWith('/api/v1') ? api : path.startsWith('/admin') ? admin : path.startsWith('/webhooks') || path.startsWith('/files') ? hooks : pub;
    if (!routers.includes(r)) return send(res, 404, { error: 'not_found' });
    await r.handle(req, res, ctx);
  });
  return { server, db, ctx };
}

async function createRazorpayLink(amountInr) {
  const r = await fetch('https://api.razorpay.com/v1/payment_links', {
    method: 'POST',
    headers: { Authorization: `Basic ${Buffer.from(`${config.razorpay.keyId}:${config.razorpay.keySecret}`).toString('base64')}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ amount: amountInr * 100, currency: 'INR' }),
  });
  return (await r.json()).short_url;
}
