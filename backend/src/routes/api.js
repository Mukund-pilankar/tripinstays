import { Router, send, HttpError } from '../http.js';
import { id, json } from '../db.js';
import { blocksDates, canAccessProperty, computeInvoice, financialYear, missedLeadValue, normalizePhone, overlaps, responseMetrics, sendDecision, trustScore } from '../domain/rules.js';
import { encrypt, decrypt, maskId, signUrl, token } from '../domain/secure.js';
import { simplePdf } from '../domain/pdf.js';
import { stopSequence } from '../jobs.js';
import { config } from '../config.js';

export const api = new Router();
const P = '/api/v1';
const now = () => new Date().toISOString();

// ---------- auth and permissions ----------
function auth(req, res, { db }) {
  const t = (req.headers.authorization ?? '').replace(/^Bearer /, '');
  const staff = t && db.prepare('SELECT * FROM staff WHERE token = ?').get(t);
  if (!staff) return send(res, 401, { error: 'unauthorized' }), false;
  req.staff = staff;
  req.owner = db.prepare('SELECT * FROM owners WHERE id = ?').get(staff.owner_id);
}
const roles = (...rs) => (req, res) => (rs.includes(req.staff.role) ? undefined : (send(res, 403, { error: 'forbidden' }), false));
function propertyAccess(db, req, propertyId) {
  const p = db.prepare('SELECT * FROM properties WHERE id = ? AND owner_id = ?').get(propertyId, req.owner.id);
  if (!p || !canAccessProperty(req.staff, propertyId, p)) throw new HttpError(403, 'forbidden_property');
  return p;
}
function ownBooking(db, req) {
  const b = db.prepare('SELECT * FROM bookings WHERE id = ? AND owner_id = ?').get(req.params.id, req.owner.id);
  if (!b) throw new HttpError(404, 'not_found');
  propertyAccess(db, req, b.property_id);
  return b;
}
const need = (body, ...keys) => { for (const k of keys) if (body[k] === undefined || body[k] === '') throw new HttpError(422, 'missing_field', k); };
const hasAddOn = (owner, ...ids) => json(owner.add_ons, []).some((a) => ids.includes(a));
const ENGAGE = ['engage', 'grow', 'managed'], GROW = ['grow', 'managed'];
const gate = (...ids) => (req, res) => (hasAddOn(req.owner, ...ids) ? undefined : (send(res, 402, { error: 'addon_required', addOns: ids }), false));
const pro = (req, res) => (req.owner.plan === 'free' ? (send(res, 402, { error: 'plan_required', plan: 'pro' }), false) : undefined);

const A = (m, p, ...h) => api.on(m, P + p, auth, ...h);

// ---------- owner login (phone OTP) ----------
// Dev mode (no SMS_PROVIDER set): the code is 123456. Plug an SMS or WhatsApp OTP sender in sendOtp.
api.on('POST', P + '/auth/otp', (req, res, { db, sendOtp }) => {
  need(req.body, 'phone');
  const phone = normalizePhone(req.body.phone);
  const code = process.env.SMS_PROVIDER ? String(Math.floor(100000 + Math.random() * 900000)) : '123456';
  db.prepare('INSERT OR REPLACE INTO otps (phone, code, expires, tries) VALUES (?, ?, ?, 0)').run(phone, code, new Date(Date.now() + 5 * 60e3).toISOString());
  sendOtp?.(phone, code);
  send(res, 200, { sent: true });
});
api.on('POST', P + '/auth/verify', (req, res, { db }) => {
  need(req.body, 'phone', 'code');
  const phone = normalizePhone(req.body.phone);
  const o = db.prepare('SELECT * FROM otps WHERE phone = ?').get(phone);
  if (!o || o.expires < new Date().toISOString() || o.tries >= 5) throw new HttpError(401, 'otp_expired');
  if (o.code !== String(req.body.code)) { db.prepare('UPDATE otps SET tries = tries + 1 WHERE phone = ?').run(phone); throw new HttpError(401, 'otp_wrong'); }
  db.prepare('DELETE FROM otps WHERE phone = ?').run(phone);
  let owner = db.prepare('SELECT * FROM owners WHERE phone = ?').get(phone);
  if (!owner) {
    owner = { id: id('o') };
    db.prepare(`INSERT INTO owners (id, name, phone, plan) VALUES (?, ?, ?, 'free')`).run(owner.id, req.body.name ?? 'Owner', phone);
  }
  const tok = token() + token();
  const existing = db.prepare(`SELECT id FROM staff WHERE owner_id = ? AND role = 'owner'`).get(owner.id);
  if (existing) db.prepare('UPDATE staff SET token = ? WHERE id = ?').run(tok, existing.id);
  else db.prepare(`INSERT INTO staff (id, owner_id, name, role, token) VALUES (?, ?, ?, 'owner', ?)`).run(id('s'), owner.id, req.body.name ?? 'Owner', tok);
  send(res, 200, { token: tok, ownerId: owner.id });
});

// ---------- properties, WhatsApp numbers and inbox ----------
A('GET', '/properties', (req, res, { db }) => send(res, 200, db.prepare('SELECT id, name, code, managed FROM properties WHERE owner_id = ?').all(req.owner.id)
  .filter((p) => canAccessProperty(req.staff, p.id, p))));
A('GET', '/wa/numbers', (req, res, { db }) => send(res, 200, db.prepare('SELECT id, display, waba_id FROM wa_numbers WHERE owner_id = ?').all(req.owner.id)));
A('GET', '/wa/conversations', (req, res, { db }) => {
  const rows = db.prepare('SELECT * FROM messages WHERE owner_id = ? ORDER BY at').all(req.owner.id);
  const by = new Map();
  for (const m of rows) {
    const c = by.get(m.guest_phone) ?? { id: m.guest_phone, numberId: m.number_id, guestPhone: m.guest_phone, messages: [] };
    c.messages.push({ id: m.id, text: m.text, outgoing: !!m.outgoing, at: m.at, status: m.status });
    by.set(m.guest_phone, c);
  }
  const names = new Map(db.prepare('SELECT phone, name FROM guests WHERE owner_id = ?').all(req.owner.id).map((g) => [g.phone, g.name]));
  send(res, 200, [...by.values()].map((c) => ({ ...c, guestName: names.get(c.guestPhone) ?? c.guestPhone })));
});

// ---------- plans, add-ons, credits (owner purchases only) ----------
A('GET', '/addons', (req, res, { db }) => {
  const price = (k) => Number(db.prepare('SELECT value FROM pricing_config WHERE key = ?').get(`addon.${k}`).value);
  send(res, 200, ['engage', 'grow', 'managed'].map((k) => ({ id: k, monthlyPriceInr: price(k) })));
});
A('GET', '/subscription', (req, res) => send(res, 200, { plan: req.owner.plan, addOns: json(req.owner.add_ons, []) }));
A('POST', '/purchases', roles('owner'), async (req, res, { db, razorpay }) => {
  const { addOnId, creditPackId } = req.body;
  let amount, desc;
  if (addOnId) { amount = Number(db.prepare('SELECT value FROM pricing_config WHERE key = ?').get(`addon.${addOnId}`)?.value); desc = `Add-on ${addOnId}`; }
  if (creditPackId) { amount = Number(db.prepare('SELECT value FROM pricing_config WHERE key = ?').get(`pack.${creditPackId}`)?.value.split(':')[1]); desc = `Credits ${creditPackId}`; }
  if (!amount) throw new HttpError(422, 'unknown_item');
  send(res, 200, { paymentLink: await razorpay.createLink({ amountInr: amount, description: desc, notes: { ownerId: req.owner.id, addOnId, creditPackId } }) });
});
A('GET', '/credits/wallet', (req, res, { db }) => send(res, 200, { balance: db.prepare('SELECT credits FROM owners WHERE id = ?').get(req.owner.id).credits }));
A('GET', '/credits/packs', (req, res, { db }) => send(res, 200, db.prepare(`SELECT key, value FROM pricing_config WHERE key LIKE 'pack.%'`).all()
  .map(({ key, value }) => ({ id: key.slice(5), credits: Number(value.split(':')[0]), priceInr: Number(value.split(':')[1]) }))));

// ---------- leads and guests ----------
A('GET', '/leads', (req, res, { db }) => send(res, 200, db.prepare('SELECT * FROM leads WHERE owner_id = ? ORDER BY created_at DESC').all(req.owner.id)
  .filter((l) => canAccessProperty(req.staff, l.property_id, db.prepare('SELECT * FROM properties WHERE id = ?').get(l.property_id)))));
A('PATCH', '/leads/:id', (req, res, { db }) => {
  const l = db.prepare('SELECT * FROM leads WHERE id = ? AND owner_id = ?').get(req.params.id, req.owner.id);
  if (!l) throw new HttpError(404, 'not_found');
  propertyAccess(db, req, l.property_id);
  if (req.body.status) {
    db.prepare('UPDATE leads SET status = ? WHERE id = ?').run(req.body.status, l.id);
    if (['confirmed', 'lost'].includes(req.body.status)) stopSequence(db, l.id, req.body.status);
  }
  if (req.body.replied && !l.first_reply_at) { db.prepare('UPDATE leads SET first_reply_at = ? WHERE id = ?').run(now(), l.id); stopSequence(db, l.id, 'ownerReplied'); }
  send(res, 200, db.prepare('SELECT * FROM leads WHERE id = ?').get(l.id));
});
A('GET', '/guests', (req, res, { db }) => send(res, 200, db.prepare('SELECT * FROM guests WHERE owner_id = ?').all(req.owner.id)));
export function upsertGuest(db, ownerId, { name, phone, source }) {
  const p = normalizePhone(phone);
  const g = db.prepare('SELECT * FROM guests WHERE owner_id = ? AND phone = ?').get(ownerId, p);
  if (g) return g;
  const gid = id('g');
  db.prepare('INSERT INTO guests (id, owner_id, name, phone, data_json) VALUES (?, ?, ?, ?, ?)').run(gid, ownerId, name, p, JSON.stringify({ source }));
  return db.prepare('SELECT * FROM guests WHERE id = ?').get(gid);
}
A('POST', '/guests/from-lead/:id', (req, res, { db }) => {
  const l = db.prepare('SELECT * FROM leads WHERE id = ? AND owner_id = ?').get(req.params.id, req.owner.id);
  if (!l) throw new HttpError(404, 'not_found');
  send(res, 200, upsertGuest(db, req.owner.id, l));
});
A('POST', '/guests/merge', roles('owner', 'manager'), (req, res, { db }) => {
  const k = db.prepare('SELECT * FROM guests WHERE id = ? AND owner_id = ?').get(req.body.keepId, req.owner.id);
  const d = db.prepare('SELECT * FROM guests WHERE id = ? AND owner_id = ?').get(req.body.duplicateId, req.owner.id);
  if (!k || !d) throw new HttpError(404, 'not_found');
  const kd = json(k.data_json), dd = json(d.data_json);
  const merged = { ...dd, ...kd, tags: [...new Set([...(kd.tags ?? []), ...(dd.tags ?? [])])], lifetimeStays: (kd.lifetimeStays ?? 0) + (dd.lifetimeStays ?? 0) };
  db.prepare('UPDATE guests SET data_json = ?, opt_in = ? WHERE id = ?').run(JSON.stringify(merged), k.opt_in && d.opt_in ? 1 : 0, k.id);
  db.prepare('UPDATE bookings SET guest_id = ? WHERE guest_id = ?').run(k.id, d.id);
  db.prepare('DELETE FROM guests WHERE id = ?').run(d.id);
  send(res, 200, db.prepare('SELECT * FROM guests WHERE id = ?').get(k.id));
});
A('POST', '/guests/:id/opt-in', (req, res, { db }) => {
  db.prepare('UPDATE guests SET opt_in = ?, opt_in_at = ?, opt_in_source = ? WHERE id = ? AND owner_id = ?').run(req.body.optIn ? 1 : 0, now(), req.body.source ?? 'owner', req.params.id, req.owner.id);
  send(res, 200, { ok: true });
});

// ---------- templates and sending ----------
A('GET', '/wa/numbers/:nid/templates', (req, res, { db }) => send(res, 200, db.prepare('SELECT * FROM templates WHERE number_id = ?').all(req.params.nid)));
A('POST', '/wa/numbers/:nid/templates', roles('owner', 'manager'), (req, res, { db }) => {
  need(req.body, 'name', 'language', 'category', 'body');
  if (req.body.category === 'marketing' && !/STOP/.test(req.body.body)) throw new HttpError(422, 'opt_out_required', 'Marketing templates must include "Reply STOP"');
  const tid = id('t');
  db.prepare('INSERT INTO templates (id, number_id, name, language, category, body) VALUES (?, ?, ?, ?, ?, ?)').run(tid, req.params.nid, req.body.name, req.body.language, req.body.category, req.body.body);
  send(res, 201, db.prepare('SELECT * FROM templates WHERE id = ?').get(tid));
});
A('POST', '/wa/send', async (req, res, { db, wa }) => {
  need(req.body, 'text');
  const g = req.body.guestPhone
    ? db.prepare('SELECT * FROM guests WHERE phone = ? AND owner_id = ?').get(normalizePhone(req.body.guestPhone), req.owner.id)
    : db.prepare('SELECT * FROM guests WHERE id = ? AND owner_id = ?').get(req.body.guestId, req.owner.id);
  if (!g) throw new HttpError(404, 'not_found');
  const d = sendDecision({ freeForm: true, category: 'service', guest: g, credits: req.owner.credits, cost: 0, tz: req.owner.tz });
  if (!d.ok) throw new HttpError(409, d.reason);
  const out = await wa.sendText(req.owner.id, g.phone, req.body.text);
  db.prepare('INSERT INTO messages (id, owner_id, guest_phone, text, outgoing, at) VALUES (?,?,?,?,1,?)').run(id('m'), req.owner.id, g.phone, req.body.text, now());
  send(res, 200, out);
});
A('POST', '/campaigns/estimate', gate(...GROW), (req, res, { db }) => {
  const recipients = db.prepare('SELECT COUNT(*) AS n FROM guests WHERE owner_id = ? AND opt_in = 1').get(req.owner.id).n;
  const credits = recipients * Number(db.prepare(`SELECT value FROM pricing_config WHERE key = 'credits.marketing'`).get().value);
  send(res, 200, { recipients, credits, balance: req.owner.credits, affordable: credits <= req.owner.credits });
});

// ---------- automations ----------
A('GET', '/automations', (req, res, { db }) => send(res, 200, db.prepare('SELECT json FROM automations WHERE owner_id = ?').all(req.owner.id).map((r) => json(r.json))));
A('POST', '/automations', gate(...ENGAGE), roles('owner', 'manager'), (req, res, { db }) => {
  need(req.body, 'trigger', 'action');
  const rule = { quietStartHour: 21, quietEndHour: 9, enabled: true, ...req.body, id: req.body.id ?? id('a') };
  db.prepare('INSERT OR REPLACE INTO automations (id, owner_id, json) VALUES (?, ?, ?)').run(rule.id, req.owner.id, JSON.stringify(rule));
  send(res, 201, rule);
});
A('GET', '/automations/runs', (req, res, { db }) => send(res, 200, db.prepare('SELECT * FROM outbox WHERE owner_id = ? ORDER BY not_before DESC LIMIT 200').all(req.owner.id)));

// ---------- engagement score ----------
A('GET', '/engagement/score', (req, res, { db }) => {
  const days = Number(req.query.days ?? 30);
  const since = new Date(Date.now() - days * 86400e3).toISOString();
  const m = responseMetrics(db.prepare('SELECT * FROM leads WHERE owner_id = ? AND created_at >= ?').all(req.owner.id, since));
  const avg = db.prepare(`SELECT AVG(json_extract(data_json, '$.total')) AS a FROM bookings WHERE owner_id = ? AND status != 'cancelled'`).get(req.owner.id).a ?? 10000;
  const out = { ...m, avgBookingValueInr: Math.round(avg), estimatedLossInr: missedLeadValue(m.missedLeads, m.conversion, avg) };
  send(res, 200, hasAddOn(req.owner, ...ENGAGE) ? out : { missedLeads: out.missedLeads, estimatedLossInr: out.estimatedLossInr, locked: true });
});

// ---------- bookings (records only) ----------
A('GET', '/bookings', (req, res, { db }) => send(res, 200, db.prepare('SELECT b.*, g.name AS guest_name, g.phone AS guest_phone FROM bookings b LEFT JOIN guests g ON g.id = b.guest_id WHERE b.owner_id = ? ORDER BY check_in').all(req.owner.id)
  .filter((b) => canAccessProperty(req.staff, b.property_id, db.prepare('SELECT * FROM properties WHERE id = ?').get(b.property_id)))
  .map((b) => ({ ...b, payments: db.prepare('SELECT amount, mode, at, is_refund FROM payments WHERE booking_id = ? ORDER BY at').all(b.id) }))));
A('POST', '/bookings', (req, res, { db }) => {
  need(req.body, 'propertyId', 'checkIn', 'checkOut', 'guest');
  propertyAccess(db, req, req.body.propertyId);
  if (req.owner.plan === 'free') {
    const month = req.body.checkIn.slice(0, 7);
    const n = db.prepare(`SELECT COUNT(*) AS n FROM bookings WHERE owner_id = ? AND substr(check_in, 1, 7) = ?`).get(req.owner.id, month).n;
    if (n >= 5) throw new HttpError(402, 'plan_limit', 'Free plan: 5 bookings a month');
  }
  const g = upsertGuest(db, req.owner.id, req.body.guest);
  const b = { id: id('b'), property_id: req.body.propertyId, unit: req.body.unit ?? null, check_in: req.body.checkIn, check_out: req.body.checkOut, status: req.body.status ?? 'tentative' };
  const clash = blocksDates(b.status) && db.prepare('SELECT * FROM bookings WHERE property_id = ?').all(b.property_id).find((o) => overlaps(b, o));
  if (clash) throw new HttpError(409, 'overlap', `Overlaps booking ${clash.id}`);
  const otaBlock = blocksDates(b.status) && db.prepare('SELECT * FROM blocked_ranges WHERE property_id = ? AND start < ? AND ? < end').get(b.property_id, b.check_out, b.check_in);
  if (otaBlock) throw new HttpError(409, 'overlap', 'Dates are booked on an OTA calendar');
  const r = req.body.rate ?? {};
  const total = (r.roomRent ?? 0) + (r.extraPerson ?? 0) + (r.food ?? 0) + (r.addOns ?? 0) - (r.discount ?? 0) + (r.taxes ?? 0);
  db.prepare('INSERT INTO bookings (id, owner_id, property_id, guest_id, lead_id, unit, check_in, check_out, status, data_json, token) VALUES (?,?,?,?,?,?,?,?,?,?,?)')
    .run(b.id, req.owner.id, b.property_id, g.id, req.body.leadId ?? null, b.unit, b.check_in, b.check_out, b.status,
      JSON.stringify({ ...req.body, guest: undefined, total, timeline: [[now(), 'Booking recorded']] }), token());
  if (req.body.leadId && b.status === 'confirmed') { db.prepare(`UPDATE leads SET status = 'confirmed' WHERE id = ?`).run(req.body.leadId); stopSequence(db, req.body.leadId, 'confirmed'); }
  send(res, 201, db.prepare('SELECT * FROM bookings WHERE id = ?').get(b.id));
});
A('PATCH', '/bookings/:id', (req, res, { db }) => {
  const b = ownBooking(db, req);
  if (req.body.status) db.prepare('UPDATE bookings SET status = ? WHERE id = ?').run(req.body.status, b.id);
  if (req.body.status === 'checkedOut') {
    const next = db.prepare(`SELECT check_in FROM bookings WHERE property_id = ? AND check_in >= ? AND status IN ('confirmed','tentative') ORDER BY check_in LIMIT 1`).get(b.property_id, b.check_out.slice(0, 10));
    db.prepare(`INSERT OR IGNORE INTO tasks (id, owner_id, property_id, kind, title, booking_id, due, checklist) VALUES (?,?,?,?,?,?,?,?)`).run(`hk_${b.id}`, req.owner.id, b.property_id,
      'housekeeping', 'Turnover cleaning', b.id, next?.check_in ?? new Date(Date.now() + 4 * 3600e3).toISOString(),
      JSON.stringify(['Change bed linen', 'Clean bathrooms', 'Restock toiletries', 'Sweep and mop', 'Check AC, geyser, TV remote', 'Clean pool', 'Empty bins', 'Photo of ready rooms'].map((label) => ({ label, done: false }))));
  }
  send(res, 200, db.prepare('SELECT * FROM bookings WHERE id = ?').get(b.id));
});
A('POST', '/bookings/:id/payments', (req, res, { db }) => {
  const b = ownBooking(db, req);
  need(req.body, 'amount', 'mode');
  if (!['cash', 'upi', 'bankTransfer', 'cardAtProperty', 'other'].includes(req.body.mode)) throw new HttpError(422, 'bad_mode');
  db.prepare('INSERT INTO payments (id, booking_id, amount, mode, at, reference, is_refund) VALUES (?,?,?,?,?,?,?)')
    .run(id('pay'), b.id, Number(req.body.amount), req.body.mode, req.body.at ?? now(), req.body.reference ?? null, req.body.isRefund ? 1 : 0);
  send(res, 201, { recorded: true, note: 'Recorded by you, collected directly' });
});
A('GET', '/dues', (req, res, { db }) => send(res, 200, db.prepare(`SELECT b.id, b.check_in, json_extract(b.data_json, '$.total') - COALESCE((SELECT SUM(CASE WHEN is_refund THEN -amount ELSE amount END) FROM payments p WHERE p.booking_id = b.id), 0) AS balance
  FROM bookings b WHERE owner_id = ? AND status IN ('tentative','confirmed','checkedIn')`).all(req.owner.id).filter((x) => x.balance > 0)));

// ---------- GST invoices ----------
A('POST', '/bookings/:id/invoices', pro, (req, res, { db }) => {
  const b = ownBooking(db, req);
  const p = db.prepare('SELECT * FROM properties WHERE id = ?').get(b.property_id);
  const gst = json(req.owner.gst_json, null);
  const data = json(b.data_json);
  const fy = financialYear(new Date());
  const inv = computeInvoice({ gst, taxable: (data.total ?? 0) - (data.rate?.taxes ?? 0), placeOfSupplyState: req.body.placeOfSupplyState ?? p.state_code, creditNote: !!req.body.creditNote });
  // Per property, per financial year, per series; serialised by SQLite.
  const seq = (db.prepare('SELECT MAX(seq) AS s FROM invoices WHERE property_id = ? AND fy = ? AND kind = ?').get(p.id, fy, inv.kind).s ?? 0) + 1;
  const number = `${inv.prefix}/${p.code}/${fy}/${String(seq).padStart(4, '0')}`;
  db.prepare('INSERT INTO invoices (id, booking_id, property_id, fy, seq, kind, number, json) VALUES (?,?,?,?,?,?,?,?)').run(id('inv'), b.id, p.id, fy, seq, inv.kind, number, JSON.stringify(inv));
  send(res, 201, { ...inv, number, pdfUrl: signUrl(`/files/invoice/${encodeURIComponent(number)}.pdf`) });
});
A('GET', '/invoices/export.csv', pro, (req, res, { db }) => {
  const rows = db.prepare('SELECT i.* FROM invoices i JOIN bookings b ON b.id = i.booking_id WHERE b.owner_id = ?').all(req.owner.id);
  send(res, 200, ['Number,Kind,SAC,Taxable,CGST,SGST,IGST,Total', ...rows.map((r) => { const j = json(r.json); return [r.number, r.kind, '996311', j.taxable, j.cgst, j.sgst, j.igst, j.total].join(','); })].join('\n'), 'text/csv');
});
A('GET', '/bookings/:id/confirmation.pdf', (req, res, { db }) => {
  const b = ownBooking(db, req);
  const d = json(b.data_json);
  const paid = db.prepare('SELECT COALESCE(SUM(CASE WHEN is_refund THEN -amount ELSE amount END), 0) AS p FROM payments WHERE booking_id = ?').get(b.id).p;
  send(res, 200, simplePdf('Booking confirmation', [`Booking ${b.id}`, `Check-in ${b.check_in}  Check-out ${b.check_out}`, `Total Rs.${d.total}  Paid Rs.${paid}  Balance Rs.${d.total - paid}`,
    'Payments are made directly to the property owner. TripInStays takes no booking fee or commission.']), 'application/pdf');
});

// ---------- guest IDs (encrypted, masked, role-limited, logged) ----------
A('POST', '/bookings/:id/ids', roles('owner', 'manager', 'staff'), (req, res, { db }) => {
  const b = ownBooking(db, req);
  need(req.body, 'type', 'number', 'imageBase64');
  const did = id('id');
  db.prepare('INSERT INTO id_documents (id, booking_id, type, number_enc, blob_enc, created_at, delete_after) VALUES (?,?,?,?,?,?,?)').run(did, b.id, req.body.type,
    encrypt(Buffer.from(req.body.number)).toString('base64'), encrypt(Buffer.from(req.body.imageBase64, 'base64')), now(),
    new Date(Date.now() + config.idRetentionDays * 86400e3).toISOString());
  send(res, 201, { id: did, masked: maskId(req.body.type, req.body.number) });
});
A('GET', '/bookings/:id/ids', roles('owner', 'manager'), (req, res, { db }) => {
  const b = ownBooking(db, req);
  const docs = db.prepare('SELECT * FROM id_documents WHERE booking_id = ?').all(b.id);
  for (const d of docs) db.prepare('INSERT INTO id_access_log (doc_id, staff_id, at) VALUES (?,?,?)').run(d.id, req.staff.id, now());
  send(res, 200, docs.map((d) => ({ id: d.id, type: d.type, masked: maskId(d.type, decrypt(Buffer.from(d.number_enc, 'base64')).toString()), url: signUrl(`/files/id/${d.id}`), deleteAfter: d.delete_after })));
});
A('GET', '/audit/id-views', roles('owner'), (req, res, { db }) => send(res, 200, db.prepare(`SELECT l.* FROM id_access_log l JOIN staff s ON s.id = l.staff_id WHERE s.owner_id = ?`).all(req.owner.id)));

// ---------- property profile sections (price, policies, location, guidebook, pre-arrival, auto-reply, repeat offer) ----------
const SECTIONS = ['price-breakdown', 'policies', 'location', 'guidebook', 'pre-arrival', 'auto-reply', 'videos', 'catalog'];
A('GET', '/properties/:pid/:section', (req, res, { db }) => {
  if (!SECTIONS.includes(req.params.section)) throw new HttpError(404, 'not_found');
  send(res, 200, json(propertyAccess(db, req, req.params.pid).profile_json)[req.params.section] ?? null);
});
A('PUT', '/properties/:pid/:section', roles('owner', 'manager'), (req, res, { db }) => {
  if (!SECTIONS.includes(req.params.section)) throw new HttpError(404, 'not_found');
  const p = propertyAccess(db, req, req.params.pid);
  const prof = { ...json(p.profile_json), [req.params.section]: req.body };
  db.prepare('UPDATE properties SET profile_json = ? WHERE id = ?').run(JSON.stringify(prof), p.id);
  send(res, 200, req.body);
});

// ---------- orders, reviews, trust ----------
A('GET', '/orders', (req, res, { db }) => send(res, 200, db.prepare('SELECT o.* FROM orders o JOIN bookings b ON b.id = o.booking_id WHERE b.owner_id = ?').all(req.owner.id)));
A('PATCH', '/orders/:id', (req, res, { db }) => {
  const o = db.prepare('SELECT o.* FROM orders o JOIN bookings b ON b.id = o.booking_id WHERE o.id = ? AND b.owner_id = ?').get(req.params.id, req.owner.id);
  if (!o) throw new HttpError(404, 'not_found');
  // Accepting reserves stock for countable add-ons; declining after acceptance releases it.
  if (o.stock_id && req.body.status !== o.status) {
    const s = db.prepare('SELECT * FROM stock WHERE id = ?').get(o.stock_id);
    if (s && req.body.status === 'accepted') {
      if (s.qty < o.qty) throw new HttpError(409, 'out_of_stock');
      db.prepare('UPDATE stock SET qty = qty - ? WHERE id = ?').run(o.qty, s.id);
    }
    if (s && o.status === 'accepted' && req.body.status === 'declined') db.prepare('UPDATE stock SET qty = qty + ? WHERE id = ?').run(o.qty, s.id);
  }
  db.prepare('UPDATE orders SET status = ? WHERE id = ?').run(req.body.status, o.id);
  // Accepted items go on the booking's extra charges (a record; guest pays at property).
  if (req.body.status === 'accepted' && o.status !== 'accepted') {
    const b = db.prepare('SELECT data_json FROM bookings WHERE id = ?').get(o.booking_id);
    const d = json(b.data_json);
    db.prepare('UPDATE bookings SET data_json = ? WHERE id = ?').run(JSON.stringify({ ...d, total: (d.total ?? 0) + o.qty * o.price, extras: [...(d.extras ?? []), { item: o.item, qty: o.qty, price: o.price }] }), o.booking_id);
  }
  send(res, 200, { ...o, status: req.body.status });
});
A('GET', '/reviews', (req, res, { db }) => send(res, 200, db.prepare('SELECT r.* FROM reviews r JOIN properties p ON p.id = r.property_id WHERE p.owner_id = ?').all(req.owner.id)));
A('POST', '/reviews/:id/reply', roles('owner', 'manager'), (req, res, { db }) => {
  db.prepare('UPDATE reviews SET owner_reply = ? WHERE id = ? AND property_id IN (SELECT id FROM properties WHERE owner_id = ?)').run(req.body.reply, req.params.id, req.owner.id);
  send(res, 200, { ok: true });
});
export function trustFor(db, ownerId) {
  const leads = db.prepare('SELECT * FROM leads WHERE owner_id = ?').all(ownerId);
  const m = responseMetrics(leads);
  const rv = db.prepare('SELECT AVG(stars) AS a, COUNT(*) AS n FROM reviews r JOIN properties p ON p.id = r.property_id WHERE p.owner_id = ?').get(ownerId);
  const bk = db.prepare(`SELECT COUNT(*) AS n, SUM(CASE WHEN status = 'cancelled' AND json_extract(data_json, '$.cancelledBy') = 'owner' THEN 1 ELSE 0 END) AS c FROM bookings WHERE owner_id = ?`).get(ownerId);
  const ver = db.prepare(`SELECT kind FROM verification_queue WHERE owner_id = ? AND status = 'verified'`).all(ownerId).map((v) => v.kind);
  return trustScore({ replyRate: m.pctReplied, medianResponseMin: m.medianFirstResponseMin ?? 240, rating: rv.a ?? 0, reviewCount: rv.n,
    propertyVerified: ver.includes('property'), ownerVerified: ver.includes('owner'), cancellationRate: bk.n ? (bk.c ?? 0) / bk.n : 0 });
}
A('GET', '/trust', (req, res, { db }) => send(res, 200, trustFor(db, req.owner.id)));
A('POST', '/verification/documents', roles('owner'), (req, res, { db }) => {
  need(req.body, 'kind');
  db.prepare('INSERT INTO verification_queue (id, owner_id, kind) VALUES (?,?,?)').run(id('v'), req.owner.id, req.body.kind);
  send(res, 201, { status: 'submitted' });
});

// ---------- managed services ----------
A('GET', '/managed/calls', gate('managed'), (req, res, { db }) => send(res, 200, db.prepare('SELECT c.* FROM call_logs c JOIN leads l ON l.id = c.lead_id WHERE l.owner_id = ?').all(req.owner.id)));
A('POST', '/managed/calls', roles('tripInStaysAgent'), (req, res, { db }) => {
  need(req.body, 'leadId', 'outcome');
  const l = db.prepare('SELECT * FROM leads WHERE id = ? AND owner_id = ?').get(req.body.leadId, req.owner.id);
  if (!l) throw new HttpError(404, 'not_found');
  propertyAccess(db, req, l.property_id);
  db.prepare('INSERT INTO call_logs (id, lead_id, agent_id, outcome, notes, at) VALUES (?,?,?,?,?,?)').run(id('call'), l.id, req.staff.id, req.body.outcome, req.body.notes ?? '', now());
  send(res, 201, { ok: true });
});

// ---------- money and expenses (records only) ----------
const CATS = ['groceries', 'utilities', 'maintenance', 'cleaning', 'laundry', 'salaries', 'commissionsToAgents', 'marketing', 'taxes', 'rent', 'other'];
A('POST', '/expenses', pro, roles('owner', 'manager'), (req, res, { db }) => {
  need(req.body, 'propertyId', 'category', 'amount', 'date');
  propertyAccess(db, req, req.body.propertyId);
  if (!CATS.includes(req.body.category) || !(Number(req.body.amount) > 0)) throw new HttpError(422, 'bad_expense');
  const eid = id('ex');
  db.prepare('INSERT INTO expenses (id, owner_id, property_id, category, amount, date, mode, note, receipt_enc) VALUES (?,?,?,?,?,?,?,?,?)').run(eid, req.owner.id, req.body.propertyId,
    req.body.category, Number(req.body.amount), req.body.date, req.body.mode ?? 'cash', req.body.note ?? '', req.body.receiptBase64 ? encrypt(Buffer.from(req.body.receiptBase64, 'base64')) : null);
  send(res, 201, { id: eid });
});
A('GET', '/expenses', pro, roles('owner', 'manager'), (req, res, { db }) => send(res, 200, db.prepare('SELECT id, property_id, category, amount, date, mode, note, receipt_enc IS NOT NULL AS has_receipt FROM expenses WHERE owner_id = ? ORDER BY date DESC').all(req.owner.id)));
A('POST', '/payouts', pro, roles('owner', 'manager'), (req, res, { db }) => {
  need(req.body, 'propertyId', 'payee', 'amount', 'date');
  propertyAccess(db, req, req.body.propertyId);
  const pid = id('po');
  db.prepare('INSERT INTO payouts (id, owner_id, property_id, payee, role, amount, date, paid, note) VALUES (?,?,?,?,?,?,?,?,?)').run(pid, req.owner.id, req.body.propertyId, req.body.payee,
    req.body.role ?? 'other', Number(req.body.amount), req.body.date, req.body.paid ? 1 : 0, req.body.note ?? '');
  send(res, 201, { id: pid });
});
A('POST', '/payouts/:id/paid', pro, roles('owner', 'manager'), (req, res, { db }) => {
  const r = db.prepare('UPDATE payouts SET paid = 1 WHERE id = ? AND owner_id = ?').run(req.params.id, req.owner.id);
  send(res, r.changes ? 200 : 404, { ok: !!r.changes });
});
/** Profit per property per month: recorded booking revenue − expenses − paid payouts. */
A('GET', '/reports/pnl', pro, roles('owner', 'manager'), (req, res, { db }) => {
  const month = req.query.month ?? new Date().toISOString().slice(0, 7);
  const prop = req.query.propertyId ?? null;
  const q = (sql) => db.prepare(sql).get(req.owner.id, month, prop, prop).v ?? 0;
  const revenue = q(`SELECT SUM(json_extract(data_json, '$.total')) v FROM bookings WHERE owner_id = ? AND substr(check_in,1,7) = ? AND status NOT IN ('cancelled','noShow') AND (? IS NULL OR property_id = ?)`);
  const expenses = q(`SELECT SUM(amount) v FROM expenses WHERE owner_id = ? AND substr(date,1,7) = ? AND (? IS NULL OR property_id = ?)`);
  const payouts = q(`SELECT SUM(amount) v FROM payouts WHERE owner_id = ? AND substr(date,1,7) = ? AND paid = 1 AND (? IS NULL OR property_id = ?)`);
  const byCategory = Object.fromEntries(db.prepare(`SELECT category, SUM(amount) v FROM expenses WHERE owner_id = ? AND substr(date,1,7) = ? AND (? IS NULL OR property_id = ?) GROUP BY category`).all(req.owner.id, month, prop, prop).map((r) => [r.category, r.v]));
  send(res, 200, { month, propertyId: prop, revenue, expenses, payouts, profit: revenue - expenses - payouts, byCategory });
});
A('GET', '/reports/expenses.csv', pro, roles('owner', 'manager'), (req, res, { db }) => {
  const rows = db.prepare('SELECT * FROM expenses WHERE owner_id = ? ORDER BY date').all(req.owner.id);
  const q = (v) => `"${String(v ?? '').replaceAll('"', '""')}"`;
  send(res, 200, ['Date,Property,Category,Amount,Mode,Note', ...rows.map((r) => [r.date, r.property_id, r.category, r.amount, r.mode, q(r.note)].join(','))].join('\n'), 'text/csv');
});

// ---------- operations: housekeeping, maintenance, staff tasks ----------
A('GET', '/tasks', (req, res, { db }) => send(res, 200, db.prepare('SELECT * FROM tasks WHERE owner_id = ? ORDER BY due').all(req.owner.id)
  .filter((t) => canAccessProperty(req.staff, t.property_id, db.prepare('SELECT * FROM properties WHERE id = ?').get(t.property_id)))
  .filter((t) => req.staff.role !== 'staff' || !t.assignee || t.assignee === req.staff.id).map((t) => ({ ...t, checklist: json(t.checklist, []) }))));
A('POST', '/tasks', roles('owner', 'manager'), (req, res, { db }) => {
  need(req.body, 'propertyId', 'kind', 'title', 'due');
  propertyAccess(db, req, req.body.propertyId);
  if (!['housekeeping', 'maintenance', 'staff'].includes(req.body.kind)) throw new HttpError(422, 'bad_kind');
  const tid = id('task');
  db.prepare('INSERT INTO tasks (id, owner_id, property_id, kind, title, priority, assignee, due, checklist, cost) VALUES (?,?,?,?,?,?,?,?,?,?)').run(tid, req.owner.id, req.body.propertyId,
    req.body.kind, req.body.title, req.body.priority ?? 'normal', req.body.assignee ?? null, req.body.due, JSON.stringify((req.body.checklist ?? []).map((label) => ({ label, done: false }))), req.body.cost ?? null);
  send(res, 201, { id: tid });
});
/** Tick a checklist item or set status; a done maintenance task with a cost is recorded as an expense. */
A('PATCH', '/tasks/:id', (req, res, { db }) => {
  const t = db.prepare('SELECT * FROM tasks WHERE id = ? AND owner_id = ?').get(req.params.id, req.owner.id);
  if (!t) throw new HttpError(404, 'not_found');
  propertyAccess(db, req, t.property_id);
  const list = json(t.checklist, []);
  if (req.body.toggle !== undefined && list[req.body.toggle]) list[req.body.toggle].done = !list[req.body.toggle].done;
  let status = req.body.status ?? (list.length ? (list.every((c) => c.done) ? 'done' : list.some((c) => c.done) ? 'inProgress' : 'open') : t.status);
  db.prepare('UPDATE tasks SET checklist = ?, status = ? WHERE id = ?').run(JSON.stringify(list), status, t.id);
  if (status === 'done' && t.status !== 'done' && t.kind === 'maintenance' && t.cost) {
    db.prepare('INSERT OR IGNORE INTO expenses (id, owner_id, property_id, category, amount, date, mode, note) VALUES (?,?,?,?,?,?,?,?)')
      .run(`ex_${t.id}`, req.owner.id, t.property_id, 'maintenance', t.cost, new Date().toISOString().slice(0, 10), 'cash', t.title);
  }
  send(res, 200, { ...t, status, checklist: list });
});

// ---------- food and extras ----------
A('GET', '/stock', (req, res, { db }) => send(res, 200, db.prepare('SELECT *, qty <= low_at AS low FROM stock WHERE owner_id = ?').all(req.owner.id)));
A('PUT', '/stock/:id', roles('owner', 'manager'), (req, res, { db }) => {
  need(req.body, 'propertyId', 'name', 'qty');
  propertyAccess(db, req, req.body.propertyId);
  db.prepare('INSERT OR REPLACE INTO stock (id, owner_id, property_id, name, qty, low_at) VALUES (?,?,?,?,?,?)').run(req.params.id, req.owner.id, req.body.propertyId, req.body.name, Math.max(0, Number(req.body.qty)), req.body.lowAt ?? 2);
  send(res, 200, { ok: true });
});
A('GET', '/kitchen/prep', (req, res, { db }) => send(res, 200, db.prepare(`SELECT item, SUM(qty) AS qty FROM orders o JOIN bookings b ON b.id = o.booking_id
  WHERE b.owner_id = ? AND o.status = 'accepted' GROUP BY item`).all(req.owner.id)));

// ---------- trust and growth ----------
A('GET', '/growth/sources', (req, res, { db }) => send(res, 200, db.prepare(`SELECT source, COUNT(*) AS leads, SUM(status = 'confirmed') AS confirmed,
  ROUND(1.0 * SUM(status = 'confirmed') / COUNT(*), 3) AS conversion FROM leads WHERE owner_id = ? GROUP BY source ORDER BY conversion DESC`).all(req.owner.id)));
A('GET', '/growth/listing/:pid', (req, res, { db }) => {
  const p = propertyAccess(db, req, req.params.pid);
  const prof = json(p.profile_json);
  const ver = db.prepare(`SELECT COUNT(*) n FROM verification_queue WHERE owner_id = ? AND status = 'verified'`).get(req.owner.id).n;
  const reviews = db.prepare('SELECT COUNT(*) n FROM reviews WHERE property_id = ?').get(p.id).n;
  const parts = [['photos', 20, (prof.photos ?? []).length >= 15], ['video', 15, (prof.videos ?? []).length > 0], ['price', 15, !!prof['price-breakdown']],
    ['policies', 10, !!prof.policies], ['location', 10, !!prof.location], ['guidebook', 10, !!prof.guidebook], ['verified', 10, ver >= 2], ['reviews', 10, reviews >= 5]];
  const score = Math.round((parts.filter((x) => x[2]).reduce((a, x) => a + x[1], 0) * 100) / parts.reduce((a, x) => a + x[1], 0));
  send(res, 200, { score, missing: parts.filter((x) => !x[2]).map((x) => x[0]) });
});

// ---------- calendar sync (iCal) ----------
A('GET', '/ical-feeds', (req, res, { db }) => send(res, 200, db.prepare('SELECT f.*, (SELECT COUNT(*) FROM blocked_ranges r WHERE r.feed_id = f.id) AS blocked FROM ical_feeds f WHERE owner_id = ?').all(req.owner.id)));
A('POST', '/ical-feeds', roles('owner', 'manager'), (req, res, { db }) => {
  need(req.body, 'propertyId', 'url');
  propertyAccess(db, req, req.body.propertyId);
  let u;
  try { u = new URL(req.body.url); } catch { throw new HttpError(422, 'bad_url'); }
  if (u.protocol !== 'https:') throw new HttpError(422, 'bad_url', 'https only');
  const fid = id('feed');
  db.prepare('INSERT INTO ical_feeds (id, owner_id, property_id, name, url) VALUES (?,?,?,?,?)').run(fid, req.owner.id, req.body.propertyId, req.body.name ?? 'OTA', u.href);
  send(res, 201, { id: fid });
});
A('DELETE', '/ical-feeds/:id', roles('owner', 'manager'), (req, res, { db }) => {
  const r = db.prepare('DELETE FROM ical_feeds WHERE id = ? AND owner_id = ?').run(req.params.id, req.owner.id);
  if (r.changes) db.prepare('DELETE FROM blocked_ranges WHERE feed_id = ?').run(req.params.id);
  send(res, r.changes ? 200 : 404, { ok: !!r.changes });
});
