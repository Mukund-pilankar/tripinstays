import { enqueue, enqueue as enqueueMsg } from './whatsapp.js';
import { json } from './db.js';

const iso = (d) => d.toISOString();
const day = (d) => d.toISOString().slice(0, 10);

/** Every minute: auto-reply, follow-ups, escalation. Idempotent via outbox idem keys. */
export function runLeadJobs(db, now = new Date(), notify = () => {}) {
  const fresh = db.prepare(`SELECT l.*, o.add_ons FROM leads l JOIN owners o ON o.id = l.owner_id WHERE l.status IN ('fresh','contacted','followUp')`).all();
  for (const l of fresh) {
    const addOns = json(l.add_ons, []);
    if (!addOns.some((a) => ['engage', 'grow', 'managed'].includes(a))) continue;
    enqueue(db, { ownerId: l.owner_id, phone: l.phone, template: 'lead_auto_reply', vars: [l.name], idemKey: `autoreply:${l.id}`, notBefore: new Date(l.created_at) });

    // Follow-ups: +2h, +1d, +3d unless replied or closed.
    const seq = db.prepare('SELECT * FROM sequences WHERE lead_id = ?').get(l.id);
    if (!seq) db.prepare('INSERT INTO sequences (lead_id, step, total, next_at) VALUES (?, 0, 3, ?)').run(l.id, iso(new Date(+new Date(l.created_at) + 2 * 3600e3)));
    else if (!seq.stopped_by && seq.step < seq.total && seq.next_at <= iso(now)) {
      enqueue(db, { ownerId: l.owner_id, phone: l.phone, template: `follow_up_${seq.step + 1}`, vars: [l.name], idemKey: `fu:${l.id}:${seq.step + 1}` });
      const gaps = [2, 24, 72].map((h) => h * 3600e3);
      db.prepare('UPDATE sequences SET step = step + 1, next_at = ? WHERE lead_id = ?').run(iso(new Date(+new Date(l.created_at) + (gaps[seq.step + 1] ?? 1e15))), l.id);
    }

    // Escalation every 30 min without a reply: staff → manager → owner.
    if (!l.first_reply_at) {
      const level = Math.min(3, Math.floor((now - new Date(l.created_at)) / (30 * 60e3)));
      if (level > l.escalation_level) {
        db.prepare('UPDATE leads SET escalation_level = ? WHERE id = ?').run(level, l.id);
        notify({ leadId: l.id, to: ['staff', 'manager', 'owner'][level - 1] });
      }
    }
  }
}

/** Stops a follow-up sequence (guest reply, owner reply, confirmed, lost). */
export const stopSequence = (db, leadId, reason) =>
  db.prepare('UPDATE sequences SET stopped_by = ? WHERE lead_id = ? AND stopped_by IS NULL').run(reason, leadId);

/** Daily 08:00 owner time: booking-based and occasion messages. */
export function runDailyJobs(db, now = new Date()) {
  const enqueue = (d, m) => enqueueMsg(d, { notBefore: now, ...m });
  const today = day(now);
  const plus = (n) => day(new Date(now.getTime() + n * 86400e3));
  const bookings = db.prepare(`SELECT b.*, g.phone, g.name AS guest_name FROM bookings b JOIN guests g ON g.id = b.guest_id WHERE b.status IN ('confirmed','checkedIn','checkedOut')`).all();
  for (const b of bookings) {
    const ci = b.check_in.slice(0, 10);
    const paid = db.prepare('SELECT COALESCE(SUM(CASE WHEN is_refund THEN -amount ELSE amount END), 0) AS p FROM payments WHERE booking_id = ?').get(b.id).p;
    const total = json(b.data_json).total ?? 0;
    for (const n of [3, 1]) {
      if (ci === plus(n) && total - paid > 0) {
        const upi = db.prepare('SELECT upi_id FROM owners WHERE id = ?').get(b.owner_id)?.upi_id;
        enqueue(db, { ownerId: b.owner_id, phone: b.phone, template: 'payment_reminder', vars: [b.guest_name, total - paid, upi ?? ''], idemKey: `pay:${b.id}:${n}` });
      }
    }
    for (const n of [2, 0]) if (ci === plus(n)) enqueue(db, { ownerId: b.owner_id, phone: b.phone, template: 'pre_arrival', vars: [b.guest_name, ci], idemKey: `pre:${b.id}:${n}` });
    if (b.status === 'checkedOut' && b.check_out.slice(0, 10) === plus(-1)) {
      enqueue(db, { ownerId: b.owner_id, phone: b.phone, template: 'checkout_thanks', vars: [b.guest_name], idemKey: `thanks:${b.id}` });
      enqueue(db, { ownerId: b.owner_id, phone: b.phone, template: 'review_request', vars: [b.guest_name, `/r/${b.token}`], idemKey: `review:${b.id}` });
    }
    if (ci.slice(5) === today.slice(5) && ci.slice(0, 4) < today.slice(0, 4)) {
      enqueue(db, { ownerId: b.owner_id, phone: b.phone, template: 'stay_anniversary', vars: [b.guest_name], category: 'marketing', idemKey: `stayanniv:${b.id}:${today.slice(0, 4)}` });
    }
  }
  for (const g of db.prepare('SELECT * FROM guests').all()) {
    const d = json(g.data_json);
    for (const [k, tpl] of [['birthday', 'birthday'], ['anniversary', 'anniversary']]) {
      if (d[k] && d[k].slice(5, 10) === today.slice(5)) {
        enqueue(db, { ownerId: g.owner_id, phone: g.phone, template: tpl, vars: [g.name], category: 'marketing', idemKey: `${k}:${g.id}:${today.slice(0, 4)}` });
      }
    }
  }
}

/** Nightly: delete ID documents past retention. */
export function runRetention(db, now = new Date()) {
  return db.prepare('DELETE FROM id_documents WHERE delete_after <= ?').run(iso(now)).changes;
}

import { parseIcal } from './domain/ical.js';
/** Every 15 minutes: pull OTA iCal feeds and replace each feed's blocked ranges. */
export async function syncIcalFeeds(db, fetcher = (u) => fetch(u, { signal: AbortSignal.timeout(15000) })) {
  for (const f of db.prepare('SELECT * FROM ical_feeds').all()) {
    try {
      const r = await fetcher(f.url);
      if (!r.ok) throw new Error(`Link returned ${r.status}`);
      const events = parseIcal(await r.text());
      db.exec('BEGIN');
      db.prepare('DELETE FROM blocked_ranges WHERE feed_id = ?').run(f.id);
      const ins = db.prepare('INSERT OR REPLACE INTO blocked_ranges (feed_id, property_id, uid, start, end) VALUES (?,?,?,?,?)');
      for (const e of events) ins.run(f.id, f.property_id, e.uid, e.start, e.end);
      db.exec('COMMIT');
      db.prepare('UPDATE ical_feeds SET last_sync = ?, error = NULL WHERE id = ?').run(new Date().toISOString(), f.id);
    } catch (e) {
      try { db.exec('ROLLBACK'); } catch {}
      db.prepare('UPDATE ical_feeds SET error = ? WHERE id = ?').run(e.message, f.id);
    }
  }
}
