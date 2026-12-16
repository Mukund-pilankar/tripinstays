import { Router, send, HttpError } from '../http.js';
import { id, json } from '../db.js';
import { encrypt } from '../domain/secure.js';
import { config } from '../config.js';
import { upsertGuest } from './api.js';
import { exportIcal } from '../domain/ical.js';

/** Mobile-first guest pages. No login; access by unguessable per-booking token. No payment buttons anywhere. */
export const pub = new Router();
const h = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const page = (title, body) => `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${h(title)} · TripInStays</title><style>body{font:16px system-ui;margin:0 auto;max-width:560px;padding:16px;color:#1b1b1b}h1{font-size:22px}
.card{border:1px solid #ddd;border-radius:12px;padding:12px;margin:12px 0}a.btn,button{display:block;background:#0E7C66;color:#fff;text-align:center;padding:12px;border-radius:10px;border:0;width:100%;font-size:16px;text-decoration:none}
input,select,textarea{width:100%;padding:10px;margin:4px 0 10px;box-sizing:border-box}small{color:#666}</style></head><body>${body}
<p><small>Pay the owner directly at the property. TripInStays takes no booking fee or commission.</small></p></body></html>`;
const html = (res, s) => send(res, 200, s, 'text/html; charset=utf-8');

function byToken(db, t) {
  const b = db.prepare('SELECT * FROM bookings WHERE token = ?').get(t);
  if (!b) throw new HttpError(404, 'not_found');
  const p = db.prepare('SELECT * FROM properties WHERE id = ?').get(b.property_id);
  return { b, p, prof: json(p.profile_json), data: json(b.data_json) };
}

pub.on('GET', '/g/:token', (req, res, { db }) => {
  const { b, p, prof } = byToken(db, req.params.token);
  const loc = prof.location ?? {}, gb = prof.guidebook ?? {}, cat = prof.catalog ?? [];
  const help = `https://wa.me/${h((p.caretaker_phone ?? '').replace('+', ''))}?text=${encodeURIComponent(`Help needed - booking ${b.id}`)}`;
  html(res, page(p.name, `<h1>${h(p.name)}</h1>
<div class="card"><b>Your stay</b><br>${h(b.check_in.slice(0, 10))} to ${h(b.check_out.slice(0, 10))} · ${h(b.status)}</div>
<a class="btn" href="${help}">Need help? WhatsApp the caretaker</a>
<div class="card"><b>Location</b><br>${h(loc.landmarks)}<br><a href="https://maps.google.com/?q=${h(loc.lat)},${h(loc.lng)}">Open in Maps</a><br>Parking: ${h(loc.parkingCars)} cars</div>
<div class="card"><b>Guidebook</b><br>Wi-Fi: ${h(gb.wifiName)} / ${h(gb.wifiPassword)}<br>${h(gb.houseRules)}<br>Check-out: ${h(gb.checkoutSteps)}</div>
<div class="card"><b>Emergency</b><br>${Object.entries(gb.emergency ?? {}).map(([k, v]) => `${h(k)}: ${h(v)}`).join('<br>')}</div>
<div class="card"><b>Order add-ons or food</b> <small>(request only, pay at property)</small>
<form method="post" action="/g/${h(req.params.token)}/orders"><select name="item">${cat.filter((c) => c.available !== false).map((c) => `<option value="${h(c.id)}">${h(c.name)} · ₹${h(c.priceInr)}</option>`).join('')}</select>
<input name="qty" type="number" min="1" value="1"><button>Send request</button></form></div>`));
});

pub.on('POST', '/g/:token/orders', (req, res, { db }) => {
  const { b, prof } = byToken(db, req.params.token);
  const f = new URLSearchParams(req.raw.toString());
  const item = (prof.catalog ?? []).find((c) => c.id === f.get('item'));
  if (!item) throw new HttpError(422, 'unknown_item');
  if (item.available === false) throw new HttpError(409, 'unavailable');
  db.prepare('INSERT INTO orders (id, booking_id, item, stock_id, qty, price, in_stay) VALUES (?,?,?,?,?,?,?)')
    .run(id('o'), b.id, item.name, item.stockId ?? null, Math.max(1, Number(f.get('qty')) || 1), item.priceInr, b.status === 'checkedIn' ? 1 : 0);
  html(res, page('Request sent', '<h1>Request sent</h1><p>The owner will confirm shortly. Pay at the property.</p>'));
});

pub.on('GET', '/g/:token/form', (req, res, { db }) => {
  const { p } = byToken(db, req.params.token);
  html(res, page('Guest form', `<h1>Guest details for ${h(p.name)}</h1>
<form method="post" enctype="application/x-www-form-urlencoded"><label>Full name<input name="name" required></label><label>Address<input name="address" required></label>
<label>Nationality<input name="nationality" value="Indian"></label><label>Purpose<input name="purpose" value="Leisure"></label><label>Vehicle no.<input name="vehicle"></label>
<label>ID type<select name="idType"><option>aadhaar</option><option>passport</option><option>drivingLicence</option><option>voterId</option></select></label>
<label>ID number<input name="idNumber" required></label>
<fieldset><legend>Foreign nationals (Form C)</legend><input name="passportNo" placeholder="Passport no."><input name="visaNo" placeholder="Visa no."><input name="visaType" placeholder="Visa type">
<input name="arrivalInIndia" type="date"><input name="nextDestination" placeholder="Next destination"></fieldset>
<label><input type="checkbox" name="rules" required style="width:auto"> I agree to the house rules</label>
<p><small>Your ID is stored encrypted, shown masked, seen only by the owner or manager, and deleted automatically after ${config.idRetentionDays} days.</small></p>
<button>Submit</button></form>`));
});

pub.on('POST', '/g/:token/form', (req, res, { db }) => {
  const { b, data } = byToken(db, req.params.token);
  const f = Object.fromEntries(new URLSearchParams(req.raw.toString()));
  if (!f.name || !f.idNumber || !f.rules) throw new HttpError(422, 'missing_field');
  const guest = { name: f.name, address: f.address, nationality: f.nationality, purpose: f.purpose, vehicle: f.vehicle, rulesSigned: true,
    formC: f.nationality && f.nationality.toLowerCase() !== 'indian' ? { passportNo: f.passportNo, visaNo: f.visaNo, visaType: f.visaType, arrivalInIndia: f.arrivalInIndia, nextDestination: f.nextDestination } : null };
  db.prepare('INSERT INTO id_documents (id, booking_id, type, number_enc, created_at, delete_after) VALUES (?,?,?,?,?,?)').run(id('id'), b.id, f.idType,
    encrypt(Buffer.from(f.idNumber)).toString('base64'), new Date().toISOString(), new Date(Date.now() + config.idRetentionDays * 86400e3).toISOString());
  db.prepare('UPDATE bookings SET data_json = ? WHERE id = ?').run(JSON.stringify({ ...data, guestForm: [...(data.guestForm ?? []), guest] }), b.id);
  html(res, page('Thank you', '<h1>Thank you</h1><p>Your details have been sent to the owner.</p>'));
});

pub.on('GET', '/r/:token', (req, res, { db }) => {
  const { p } = byToken(db, req.params.token);
  html(res, page('Review', `<h1>How was ${h(p.name)}?</h1><form method="post"><select name="stars">${[5, 4, 3, 2, 1].map((s) => `<option>${s}</option>`).join('')}</select>
<textarea name="text" rows="4" placeholder="Tell other guests about your stay"></textarea><button>Submit review</button></form>`));
});

pub.on('POST', '/r/:token', (req, res, { db }) => {
  const { b, p } = byToken(db, req.params.token);
  const f = new URLSearchParams(req.raw.toString());
  const stars = Math.min(5, Math.max(1, Number(f.get('stars')) || 0));
  // Every rating is stored and shown; nothing is filtered.
  db.prepare('INSERT OR REPLACE INTO reviews (id, property_id, booking_id, stars, text, at) VALUES (?,?,?,?,?,?)').run(id('r'), p.id, b.id, stars, f.get('text') ?? '', new Date().toISOString());
  const google = stars >= 4 && p.google_review_url ? `<a class="btn" href="${h(p.google_review_url)}">Also review us on Google</a>` : '';
  html(res, page('Thanks', `<h1>Thank you for your review</h1>${google}`));
});

pub.on('GET', '/ref/:code', (req, res, { db }) => {
  const g = db.prepare(`SELECT g.*, o.id AS oid FROM guests g JOIN owners o ON o.id = g.owner_id WHERE json_extract(g.data_json, '$.referralCode') = ?`).get(req.params.code);
  if (!g) throw new HttpError(404, 'not_found');
  html(res, page('Invitation', `<h1>${h(g.name)} invited you</h1><form method="post"><input name="name" placeholder="Your name" required><input name="phone" placeholder="Mobile" required><button>Contact owner directly</button></form>`));
});

pub.on('POST', '/ref/:code', (req, res, { db }) => {
  const g = db.prepare(`SELECT * FROM guests WHERE json_extract(data_json, '$.referralCode') = ?`).get(req.params.code);
  if (!g) throw new HttpError(404, 'not_found');
  const f = new URLSearchParams(req.raw.toString());
  const prop = db.prepare('SELECT id FROM properties WHERE owner_id = ? LIMIT 1').get(g.owner_id);
  db.prepare('INSERT INTO leads (id, owner_id, property_id, name, phone, source, referral_code, created_at) VALUES (?,?,?,?,?,?,?,?)')
    .run(id('l'), g.owner_id, prop?.id, f.get('name'), f.get('phone'), 'referral', req.params.code, new Date().toISOString());
  upsertGuest(db, g.owner_id, { name: f.get('name'), phone: f.get('phone'), source: 'referral' });
  html(res, page('Sent', '<h1>Thanks!</h1><p>The owner will contact you on WhatsApp.</p>'));
});

/** Portal listing data: badges, Trusted Host, policies, location, price breakdown, reviews. No Book Now or pay buttons. */
pub.on('GET', '/api/public/listings/:pid', (req, res, { db, trustFor }) => {
  const p = db.prepare('SELECT * FROM properties WHERE id = ?').get(req.params.pid);
  if (!p) throw new HttpError(404, 'not_found');
  const prof = json(p.profile_json);
  const t = trustFor(db, p.owner_id);
  const reviews = db.prepare('SELECT stars, text, owner_reply, at FROM reviews WHERE property_id = ? ORDER BY at DESC').all(p.id);
  const ver = db.prepare(`SELECT kind FROM verification_queue WHERE owner_id = ? AND status = 'verified'`).all(p.owner_id).map((v) => v.kind);
  send(res, 200, { id: p.id, name: p.name, trustedHostScore: t.score, badges: { verifiedProperty: ver.includes('property'), verifiedOwner: ver.includes('owner') },
    priceBreakdown: prof['price-breakdown'] ?? null, policies: prof.policies ?? [], location: prof.location ?? null, videos: prof.videos ?? [], reviews, contact: 'owner_direct' });
});

/** Export calendar for OTAs: dates only, no guest details. */
pub.on('GET', '/ical/:file', (req, res, { db }) => {
  const p = db.prepare('SELECT * FROM properties WHERE public_token = ?').get(req.params.file.replace(/\.ics$/, ''));
  if (!p) throw new HttpError(404, 'not_found');
  const bs = db.prepare(`SELECT id, check_in, check_out FROM bookings WHERE property_id = ? AND status IN ('tentative','confirmed','checkedIn')`).all(p.id);
  send(res, 200, exportIcal(p.name, bs), 'text/calendar; charset=utf-8');
});
