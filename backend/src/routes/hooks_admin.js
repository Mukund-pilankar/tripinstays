import { Router, send, HttpError } from '../http.js';
import { id, json } from '../db.js';
import { hmacOk, verifySignedUrl, decrypt } from '../domain/secure.js';
import { isOptOut, normalizePhone } from '../domain/rules.js';
import { stopSequence } from '../jobs.js';
import { config } from '../config.js';

export const hooks = new Router();

// Meta webhook verification
hooks.on('GET', '/webhooks/whatsapp', (req, res) =>
  req.query['hub.verify_token'] === config.wa.verifyToken ? send(res, 200, req.query['hub.challenge'] ?? '', 'text/plain') : send(res, 403, { error: 'forbidden' }));

/** Inbound messages open the 24h window, stop follow-ups, handle STOP; statuses update the run log. */
hooks.on('POST', '/webhooks/whatsapp', (req, res, { db }) => {
  if (config.wa.appSecret && !hmacOk(config.wa.appSecret, req.raw, req.headers['x-hub-signature-256'])) return send(res, 401, { error: 'bad_signature' });
  for (const e of req.body.entry ?? []) for (const c of e.changes ?? []) {
    const v = c.value ?? {};
    const num = db.prepare('SELECT * FROM wa_numbers WHERE phone_number_id = ?').get(v.metadata?.phone_number_id);
    for (const m of v.messages ?? []) {
      if (!num) continue;
      const phone = normalizePhone(`+${m.from}`);
      db.prepare('UPDATE guests SET last_inbound_at = ? WHERE owner_id = ? AND phone = ?').run(new Date().toISOString(), num.owner_id, phone);
      db.prepare('INSERT OR IGNORE INTO messages (id, owner_id, number_id, guest_phone, text, outgoing, at) VALUES (?,?,?,?,?,0,?)').run(m.id ?? id('m'), num.owner_id, num.id, phone, m.text?.body ?? `[${m.type}]`, new Date().toISOString());
      for (const l of db.prepare(`SELECT id FROM leads WHERE owner_id = ? AND phone = ?`).all(num.owner_id, phone)) stopSequence(db, l.id, 'guestReplied');
      if (isOptOut(m.text?.body)) db.prepare('UPDATE guests SET opt_in = 0, opt_in_at = ?, opt_in_source = ? WHERE owner_id = ? AND phone = ?').run(new Date().toISOString(), 'whatsapp_stop', num.owner_id, phone);
    }
    for (const s of v.statuses ?? []) {
      db.prepare('UPDATE outbox SET status = ?, fail_reason = ? WHERE wa_message_id = ?').run(s.status, s.errors?.[0]?.title ?? null, s.id);
    }
  }
  send(res, 200, { ok: true });
});

/** Razorpay: owner subscription, add-on and credit purchases only. */
hooks.on('POST', '/webhooks/razorpay', (req, res, { db }) => {
  if (!hmacOk(config.razorpay.webhookSecret, req.raw, req.headers['x-razorpay-signature'])) return send(res, 401, { error: 'bad_signature' });
  if (req.body.event === 'payment_link.paid') {
    const n = req.body.payload?.payment_link?.entity?.notes ?? {};
    const o = db.prepare('SELECT * FROM owners WHERE id = ?').get(n.ownerId);
    if (o && n.addOnId) db.prepare('UPDATE owners SET add_ons = ? WHERE id = ?').run(JSON.stringify([...new Set([...json(o.add_ons, []), n.addOnId])]), o.id);
    if (o && n.creditPackId) {
      const v = db.prepare('SELECT value FROM pricing_config WHERE key = ?').get(`pack.${n.creditPackId}`);
      if (v) db.prepare('UPDATE owners SET credits = credits + ? WHERE id = ?').run(Number(v.value.split(':')[0]), o.id);
    }
  }
  send(res, 200, { ok: true });
});

/** Signed, short-lived file access (ID images); each access is logged by the API that signed it. */
hooks.on('GET', '/files/id/:id', (req, res, { db }) => {
  if (!verifySignedUrl(`/files/id/${req.params.id}`, req.query.exp, req.query.sig)) return send(res, 403, { error: 'expired_or_invalid' });
  const d = db.prepare('SELECT * FROM id_documents WHERE id = ?').get(req.params.id);
  if (!d?.blob_enc) throw new HttpError(404, 'not_found');
  send(res, 200, decrypt(d.blob_enc), 'image/jpeg');
});

// ---------- admin (TripInStays staff), protected by ADMIN_TOKEN ----------
export const admin = new Router();
const adminAuth = (req, res) => (process.env.ADMIN_TOKEN && req.headers.authorization === `Bearer ${process.env.ADMIN_TOKEN}` ? undefined : (send(res, 401, { error: 'unauthorized' }), false));
admin.on('GET', '/admin/verification', adminAuth, (req, res, { db }) => send(res, 200, db.prepare(`SELECT * FROM verification_queue WHERE status = 'submitted'`).all()));
admin.on('POST', '/admin/verification/:id', adminAuth, (req, res, { db }) => {
  db.prepare('UPDATE verification_queue SET status = ?, note = ? WHERE id = ?').run(req.body.status, req.body.note ?? null, req.params.id);
  send(res, 200, { ok: true });
});
admin.on('PUT', '/admin/pricing/:key', adminAuth, (req, res, { db }) => {
  db.prepare('INSERT OR REPLACE INTO pricing_config (key, value) VALUES (?, ?)').run(req.params.key, String(req.body.value));
  send(res, 200, { ok: true });
});
admin.on('POST', '/admin/festivals', adminAuth, (req, res, { db }) => {
  db.prepare('INSERT INTO festivals (name, date) VALUES (?, ?)').run(req.body.name, req.body.date);
  send(res, 201, { ok: true });
});
admin.on('POST', '/admin/agents', adminAuth, (req, res, { db }) => {
  const sid = id('agent');
  db.prepare(`INSERT INTO staff (id, owner_id, name, role, token) VALUES (?, ?, ?, 'tripInStaysAgent', ?)`).run(sid, req.body.ownerId, req.body.name, req.body.token);
  send(res, 201, { id: sid });
});
