import { DatabaseSync } from 'node:sqlite';
import { config } from './config.js';

const schema = `
CREATE TABLE IF NOT EXISTS owners (id TEXT PRIMARY KEY, name TEXT, phone TEXT, plan TEXT DEFAULT 'free', add_ons TEXT DEFAULT '[]',
  upi_id TEXT, gst_json TEXT, credits INTEGER DEFAULT 0, tz TEXT DEFAULT 'Asia/Kolkata');
CREATE TABLE IF NOT EXISTS staff (id TEXT PRIMARY KEY, owner_id TEXT, name TEXT, role TEXT CHECK(role IN ('owner','manager','staff','tripInStaysAgent')),
  property_ids TEXT DEFAULT '[]', token TEXT UNIQUE);
CREATE TABLE IF NOT EXISTS properties (id TEXT PRIMARY KEY, owner_id TEXT, name TEXT, code TEXT, state_code TEXT, managed INTEGER DEFAULT 0,
  caretaker_phone TEXT, google_review_url TEXT, profile_json TEXT DEFAULT '{}', public_token TEXT UNIQUE);
CREATE TABLE IF NOT EXISTS wa_numbers (id TEXT PRIMARY KEY, owner_id TEXT, phone_number_id TEXT, waba_id TEXT, display TEXT);
CREATE TABLE IF NOT EXISTS leads (id TEXT PRIMARY KEY, owner_id TEXT, property_id TEXT, name TEXT, phone TEXT, source TEXT, status TEXT DEFAULT 'fresh',
  referral_code TEXT, created_at TEXT, first_reply_at TEXT, assigned_to TEXT, escalation_level INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS guests (id TEXT PRIMARY KEY, owner_id TEXT, name TEXT, phone TEXT, data_json TEXT DEFAULT '{}', opt_in INTEGER DEFAULT 0,
  opt_in_at TEXT, opt_in_source TEXT, last_inbound_at TEXT, UNIQUE(owner_id, phone));
CREATE TABLE IF NOT EXISTS bookings (id TEXT PRIMARY KEY, owner_id TEXT, property_id TEXT, guest_id TEXT, lead_id TEXT, unit TEXT,
  check_in TEXT, check_out TEXT, status TEXT, data_json TEXT DEFAULT '{}', token TEXT UNIQUE);
CREATE TABLE IF NOT EXISTS payments (id TEXT PRIMARY KEY, booking_id TEXT, amount INTEGER, mode TEXT, at TEXT, reference TEXT, is_refund INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS invoices (id TEXT PRIMARY KEY, booking_id TEXT, property_id TEXT, fy TEXT, seq INTEGER, kind TEXT, number TEXT UNIQUE, json TEXT);
CREATE TABLE IF NOT EXISTS id_documents (id TEXT PRIMARY KEY, booking_id TEXT, type TEXT, number_enc TEXT, blob_enc BLOB, created_at TEXT, delete_after TEXT);
CREATE TABLE IF NOT EXISTS id_access_log (doc_id TEXT, staff_id TEXT, at TEXT);
CREATE TABLE IF NOT EXISTS templates (id TEXT PRIMARY KEY, number_id TEXT, name TEXT, language TEXT, category TEXT, body TEXT, status TEXT DEFAULT 'pending');
CREATE TABLE IF NOT EXISTS automations (id TEXT PRIMARY KEY, owner_id TEXT, json TEXT);
CREATE TABLE IF NOT EXISTS sequences (lead_id TEXT PRIMARY KEY, step INTEGER DEFAULT 0, total INTEGER, next_at TEXT, stopped_by TEXT);
CREATE TABLE IF NOT EXISTS outbox (id TEXT PRIMARY KEY, owner_id TEXT, guest_phone TEXT, template TEXT, vars TEXT, category TEXT, idem_key TEXT UNIQUE,
  status TEXT DEFAULT 'queued', attempts INTEGER DEFAULT 0, not_before TEXT, wa_message_id TEXT, fail_reason TEXT, rule_id TEXT);
CREATE TABLE IF NOT EXISTS orders (id TEXT PRIMARY KEY, booking_id TEXT, item TEXT, stock_id TEXT, qty INTEGER, price INTEGER, in_stay INTEGER, status TEXT DEFAULT 'pending');
CREATE TABLE IF NOT EXISTS reviews (id TEXT PRIMARY KEY, property_id TEXT, booking_id TEXT UNIQUE, stars INTEGER, text TEXT, owner_reply TEXT, at TEXT);
CREATE TABLE IF NOT EXISTS pricing_config (key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE IF NOT EXISTS festivals (name TEXT, date TEXT);
CREATE TABLE IF NOT EXISTS verification_queue (id TEXT PRIMARY KEY, owner_id TEXT, kind TEXT, status TEXT DEFAULT 'submitted', note TEXT);
CREATE TABLE IF NOT EXISTS expenses (id TEXT PRIMARY KEY, owner_id TEXT, property_id TEXT, category TEXT, amount INTEGER, date TEXT, mode TEXT, note TEXT, receipt_enc BLOB);
CREATE TABLE IF NOT EXISTS payouts (id TEXT PRIMARY KEY, owner_id TEXT, property_id TEXT, payee TEXT, role TEXT, amount INTEGER, date TEXT, paid INTEGER DEFAULT 0, note TEXT);
CREATE TABLE IF NOT EXISTS tasks (id TEXT PRIMARY KEY, owner_id TEXT, property_id TEXT, kind TEXT, title TEXT, status TEXT DEFAULT 'open', priority TEXT DEFAULT 'normal', assignee TEXT, booking_id TEXT, due TEXT, checklist TEXT DEFAULT '[]', cost INTEGER);
CREATE TABLE IF NOT EXISTS stock (id TEXT PRIMARY KEY, owner_id TEXT, property_id TEXT, name TEXT, qty INTEGER, low_at INTEGER DEFAULT 2);
CREATE TABLE IF NOT EXISTS ical_feeds (id TEXT PRIMARY KEY, owner_id TEXT, property_id TEXT, name TEXT, url TEXT, last_sync TEXT, error TEXT);
CREATE TABLE IF NOT EXISTS blocked_ranges (feed_id TEXT, property_id TEXT, uid TEXT, start TEXT, end TEXT, PRIMARY KEY (feed_id, uid));
CREATE TABLE IF NOT EXISTS messages (id TEXT PRIMARY KEY, owner_id TEXT, number_id TEXT, guest_phone TEXT, text TEXT, outgoing INTEGER, at TEXT, status TEXT DEFAULT 'sent');
CREATE TABLE IF NOT EXISTS otps (phone TEXT PRIMARY KEY, code TEXT, expires TEXT, tries INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS call_logs (id TEXT PRIMARY KEY, lead_id TEXT, agent_id TEXT, outcome TEXT, notes TEXT, at TEXT);
`;

export function openDb(path = config.dbPath) {
  const db = new DatabaseSync(path);
  db.exec('PRAGMA foreign_keys = ON;');
  db.exec(schema);
  const seed = db.prepare('INSERT OR IGNORE INTO pricing_config (key, value) VALUES (?, ?)');
  // Credits per template message by category (editable in admin; based on Meta India per-message pricing).
  for (const [k, v] of [['credits.marketing', '1'], ['credits.utility', '0'], ['addon.engage', '1499'], ['addon.grow', '3999'], ['addon.managed', '7999'],
    ['pack.c500', '500:499'], ['pack.c2000', '2000:1799'], ['pack.c5000', '5000:3999']]) seed.run(k, v);
  return db;
}

export const json = (s, d = {}) => { try { return s ? JSON.parse(s) : d; } catch { return d; } };
export const id = (p) => `${p}_${crypto.randomUUID().replaceAll('-', '').slice(0, 16)}`;
