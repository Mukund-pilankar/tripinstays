// Demo data for a fresh database: run `npm run seed` (owner phone 9820000000, OTP 123456 in dev mode).
import { openDb } from './db.js';
import { token } from './domain/secure.js';

export function seed(db) {
  if (db.prepare('SELECT COUNT(*) n FROM owners').get().n) return false;
  const now = Date.now(), iso = (h) => new Date(now + h * 3600e3).toISOString(), day = (d) => iso(d * 24).slice(0, 10);
  db.prepare(`INSERT INTO owners (id, name, phone, plan, add_ons, credits, upi_id, gst_json) VALUES ('o_demo','Demo Owner','+919820000000','business','["managed"]',500,'demo@upi',?)`)
    .run(JSON.stringify({ legalName: 'Sahyadri Stays LLP', gstin: '27ABCDE1234F1Z5', stateCode: '27', ratePercent: 12 }));
  db.prepare(`INSERT INTO staff (id, owner_id, name, role, token) VALUES ('s_demo','o_demo','Demo Owner','owner',?)`).run(token());
  db.prepare(`INSERT INTO properties (id, owner_id, name, code, state_code, managed, caretaker_phone, public_token) VALUES
    ('p1','o_demo','Lonavala Villa','P1','27',1,'+919800000010',?), ('p2','o_demo','Alibaug Cottage','P2','27',0,'+919800000011',?)`).run(token(), token());
  db.prepare(`INSERT INTO wa_numbers (id, owner_id, phone_number_id, waba_id, display) VALUES ('n1','o_demo','PNID1','waba_1','+91 98200 11111'),('n2','o_demo','PNID2','waba_1','+91 98200 22222')`).run();
  const lead = db.prepare('INSERT INTO leads (id, owner_id, property_id, name, phone, source, status, created_at) VALUES (?,?,?,?,?,?,?,?)');
  lead.run('l1', 'o_demo', 'p1', 'Rahul Mehta', '+919820000001', 'portal', 'fresh', iso(-0.3));
  lead.run('l2', 'o_demo', 'p1', 'Priya Nair', '+919820000002', 'whatsapp', 'contacted', iso(-5));
  lead.run('l3', 'o_demo', 'p2', 'Amit Shah', '+919820000003', 'portal', 'confirmed', iso(-48));
  const g = db.prepare('INSERT INTO guests (id, owner_id, name, phone, opt_in, data_json, last_inbound_at) VALUES (?,?,?,?,?,?,?)');
  g.run('g1', 'o_demo', 'Rahul Mehta', '+919820000001', 0, '{}', iso(-0.3));
  g.run('g2', 'o_demo', 'Amit Shah', '+919820000003', 1, '{"lifetimeStays":2}', iso(-72));
  const msg = db.prepare('INSERT INTO messages (id, owner_id, number_id, guest_phone, text, outgoing, at) VALUES (?,?,?,?,?,?,?)');
  msg.run('m1', 'o_demo', 'n1', '+919820000001', 'Hi, is the villa free 20–22 Dec for 4 people?', 0, iso(-0.3));
  msg.run('m2', 'o_demo', 'n2', '+919820000003', 'Thanks for the stay!', 0, iso(-72));
  msg.run('m3', 'o_demo', 'n2', '+919820000003', 'Glad you liked it!', 1, iso(-71));
  db.prepare(`INSERT INTO bookings (id, owner_id, property_id, guest_id, unit, check_in, check_out, status, data_json, token) VALUES (?,?,?,?,?,?,?,?,?,?)`)
    .run('b1', 'o_demo', 'p1', 'g2', null, day(0), day(2), 'confirmed', JSON.stringify({ total: 31000, rate: { roomRent: 24000, food: 6000, addOns: 2000, discount: 1000 } }), token());
  db.prepare(`INSERT INTO payments (id, booking_id, amount, mode, at) VALUES ('pay1','b1',10000,'upi',?)`).run(iso(-240));
  db.prepare(`INSERT INTO expenses (id, owner_id, property_id, category, amount, date, mode, note) VALUES ('e1','o_demo','p1','groceries',4200,?,'upi','Weekly ration')`).run(day(-3));
  return true;
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const db = openDb();
  console.log(seed(db) ? 'Seeded demo data' : 'Database already has data');
}
