import { config } from './config.js';
import { id, json } from './db.js';
import { sendDecision } from './domain/rules.js';

/** Queue a template send. idemKey makes jobs safe to re-run. */
export function enqueue(db, { ownerId, phone, template, vars = [], category = 'utility', idemKey, notBefore = new Date(), ruleId = null }) {
  db.prepare(`INSERT OR IGNORE INTO outbox (id, owner_id, guest_phone, template, vars, category, idem_key, not_before, rule_id)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`).run(id('msg'), ownerId, phone, template, JSON.stringify(vars), category, idemKey, notBefore.toISOString(), ruleId);
}

async function callGraph(phoneNumberId, body) {
  if (!config.wa.token) return { messages: [{ id: `dry_${Date.now()}` }] }; // dry run without credentials
  const r = await fetch(`${config.wa.graph}/${phoneNumberId}/messages`, {
    method: 'POST', headers: { Authorization: `Bearer ${config.wa.token}`, 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  });
  if (!r.ok) throw new Error(`graph_${r.status}`);
  return r.json();
}

/** Drain due messages with checks for opt-in, quiet hours, credits; retries up to 3 times. Rate-limited per run. */
export async function processOutbox(db, { now = new Date(), limit = 50, send = callGraph } = {}) {
  const due = db.prepare(`SELECT * FROM outbox WHERE status = 'queued' AND not_before <= ? ORDER BY not_before LIMIT ?`).all(now.toISOString(), limit);
  const cost = (cat) => Number(db.prepare('SELECT value FROM pricing_config WHERE key = ?').get(`credits.${cat}`)?.value ?? 0);
  for (const m of due) {
    const owner = db.prepare('SELECT * FROM owners WHERE id = ?').get(m.owner_id);
    const guest = db.prepare('SELECT * FROM guests WHERE owner_id = ? AND phone = ?').get(m.owner_id, m.guest_phone) ?? { opt_in: 0 };
    const c = cost(m.category);
    const d = sendDecision({ freeForm: false, category: m.category, guest, credits: owner.credits, cost: c, now, tz: owner.tz });
    if (d.defer) { db.prepare('UPDATE outbox SET not_before = ? WHERE id = ?').run(d.defer.toISOString(), m.id); continue; }
    if (!d.ok) { db.prepare(`UPDATE outbox SET status = 'failed', fail_reason = ? WHERE id = ?`).run(d.reason, m.id); continue; }
    const number = db.prepare('SELECT * FROM wa_numbers WHERE owner_id = ? LIMIT 1').get(m.owner_id);
    try {
      const res = await send(number?.phone_number_id ?? 'none', {
        messaging_product: 'whatsapp', to: m.guest_phone.replace('+', ''), type: 'template',
        template: { name: m.template, language: { code: 'en' }, components: [{ type: 'body', parameters: json(m.vars, []).map((t) => ({ type: 'text', text: String(t) })) }] },
      });
      db.prepare(`UPDATE outbox SET status = 'sent', wa_message_id = ? WHERE id = ?`).run(res.messages[0].id, m.id);
      if (c) db.prepare('UPDATE owners SET credits = credits - ? WHERE id = ?').run(c, m.owner_id);
    } catch (e) {
      const attempts = m.attempts + 1;
      db.prepare(`UPDATE outbox SET attempts = ?, status = ?, fail_reason = ?, not_before = ? WHERE id = ?`)
        .run(attempts, attempts >= 3 ? 'failed' : 'queued', e.message, new Date(now.getTime() + attempts * 60e3).toISOString(), m.id);
    }
  }
}
