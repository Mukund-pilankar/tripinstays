import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { setup } from './helpers.js';
import { processOutbox } from '../src/whatsapp.js';
import { runLeadJobs, runDailyJobs, runRetention } from '../src/jobs.js';

test('auth and roles', async () => {
  const t = await setup();
  assert.equal((await t.call('GET', '/api/v1/bookings', undefined, 'nope')).status, 401);
  assert.equal((await t.call('POST', '/api/v1/purchases', { addOnId: 'engage' }, 'tok-staff')).status, 403);
  assert.match((await t.call('POST', '/api/v1/purchases', { addOnId: 'engage' })).body.paymentLink, /rzp/);
  t.close();
});

test('bookings: overlap, payments, dues, invoices with FY numbering, lead confirmed', async () => {
  const t = await setup();
  t.db.prepare(`INSERT INTO leads (id, owner_id, property_id, name, phone, source, created_at) VALUES ('l1','o1','p1','Rahul','9820000001','portal',?)`).run(new Date().toISOString());
  const b = await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-01-10', checkOut: '2027-01-12', status: 'confirmed', leadId: 'l1', guest: { name: 'Rahul', phone: '9820000001' }, rate: { roomRent: 10000 } });
  assert.equal(b.status, 201);
  assert.equal(t.db.prepare(`SELECT status FROM leads WHERE id='l1'`).get().status, 'confirmed');
  assert.equal((await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-01-11', checkOut: '2027-01-13', status: 'confirmed', guest: { name: 'X', phone: '9820000002' } })).status, 409);
  assert.equal((await t.call('POST', '/api/v1/bookings', { propertyId: 'p2', checkIn: '2027-01-11', checkOut: '2027-01-13', guest: { name: 'X', phone: '9820000002' } }, 'tok-staff')).status, 403);
  await t.call('POST', `/api/v1/bookings/${b.body.id}/payments`, { amount: 4000, mode: 'upi' });
  assert.equal((await t.call('POST', `/api/v1/bookings/${b.body.id}/payments`, { amount: 1, mode: 'gateway' })).status, 422);
  assert.equal((await t.call('GET', '/api/v1/dues')).body[0].balance, 6000);
  const i1 = await t.call('POST', `/api/v1/bookings/${b.body.id}/invoices`, {});
  const i2 = await t.call('POST', `/api/v1/bookings/${b.body.id}/invoices`, {});
  assert.match(i1.body.number, /^INV\/P1\/\d{4}-\d{2}\/0001$/);
  assert.match(i2.body.number, /0002$/);
  assert.equal(i1.body.cgst + i1.body.sgst, 1200);
  assert.match((await t.call('GET', '/api/v1/invoices/export.csv')).body, /INV\/P1/);
  t.close();
});

test('free plan limit and gates', async () => {
  const t = await setup({ plan: 'free', addOns: [] });
  for (let i = 0; i < 5; i++) assert.equal((await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: `2027-02-0${i + 1}`, checkOut: `2027-02-0${i + 2}`, status: 'cancelled', guest: { name: 'G', phone: `98200000${10 + i}` } })).status, 201);
  assert.equal((await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-02-20', checkOut: '2027-02-21', guest: { name: 'G', phone: '9820000099' } })).status, 402);
  assert.equal((await t.call('POST', '/api/v1/automations', { trigger: 'lead_created', action: 'sendTemplate' })).status, 402);
  assert.equal((await t.call('GET', '/api/v1/engagement/score')).body.locked, true);
  t.close();
});

test('IDs: encrypted, masked, staff cannot view, views logged, retention', async () => {
  const t = await setup();
  const b = await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-03-01', checkOut: '2027-03-02', guest: { name: 'R', phone: '9820000001' } });
  const up = await t.call('POST', `/api/v1/bookings/${b.body.id}/ids`, { type: 'aadhaar', number: '123456789012', imageBase64: Buffer.from('img').toString('base64') });
  assert.equal(up.body.masked, 'XXXX XXXX 9012');
  assert.ok(!t.db.prepare('SELECT number_enc FROM id_documents').get().number_enc.includes('1234'));
  assert.equal((await t.call('GET', `/api/v1/bookings/${b.body.id}/ids`, undefined, 'tok-staff')).status, 403);
  const list = await t.call('GET', `/api/v1/bookings/${b.body.id}/ids`);
  const img = await fetch(t.base + list.body[0].url);
  assert.equal(await img.text(), 'img');
  assert.equal((await t.call('GET', '/api/v1/audit/id-views')).body.length, 1);
  assert.equal(runRetention(t.db, new Date(Date.now() + 91 * 86400e3)), 1);
  t.close();
});

test('automations: auto-reply, follow-ups stop on reply, STOP opt-out, credits, escalation', async () => {
  const t = await setup();
  const created = new Date('2026-12-09T05:00:00Z');
  t.db.prepare(`INSERT INTO leads (id, owner_id, property_id, name, phone, source, created_at) VALUES ('l1','o1','p1','Rahul','+919820000001','portal',?)`).run(created.toISOString());
  t.db.prepare(`INSERT INTO guests (id, owner_id, name, phone, opt_in, data_json) VALUES ('g1','o1','Rahul','+919820000001',1,'{"birthday":"1990-12-09"}')`).run();
  const notes = [];
  runLeadJobs(t.db, new Date(created.getTime() + 61 * 60e3), (n) => notes.push(n));
  runLeadJobs(t.db, new Date(created.getTime() + 61 * 60e3));
  assert.equal(t.db.prepare(`SELECT COUNT(*) n FROM outbox WHERE template='lead_auto_reply'`).get().n, 1); // idempotent
  assert.deepEqual(notes.map((n) => n.to), ['manager']);
  runLeadJobs(t.db, new Date(created.getTime() + 3 * 3600e3));
  assert.equal(t.db.prepare(`SELECT COUNT(*) n FROM outbox WHERE template='follow_up_1'`).get().n, 1);
  const sig = (b) => createHmac('sha256', 'dev').update(b).digest('hex');
  const inbound = JSON.stringify({ entry: [{ changes: [{ value: { metadata: { phone_number_id: 'PNID' }, messages: [{ from: '919820000001', text: { body: 'STOP' } }] } }] }] });
  await fetch(t.base + '/webhooks/whatsapp', { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-hub-signature-256': sig(inbound) }, body: inbound });
  assert.equal(t.db.prepare(`SELECT stopped_by FROM sequences WHERE lead_id='l1'`).get().stopped_by, 'guestReplied');
  assert.equal(t.db.prepare(`SELECT opt_in FROM guests WHERE id='g1'`).get().opt_in, 0);
  runDailyJobs(t.db, new Date('2026-12-09T02:30:00Z'));
  await processOutbox(t.db, { now: new Date('2026-12-09T06:00:00Z'), send: async () => ({ messages: [{ id: 'wamid1' }] }) });
  assert.equal(t.db.prepare(`SELECT status, fail_reason FROM outbox WHERE template='birthday'`).get().fail_reason, 'no_opt_in');
  assert.equal(t.db.prepare(`SELECT status FROM outbox WHERE template='lead_auto_reply'`).get().status, 'sent');
  t.close();
});

test('razorpay webhook activates add-on and credits; bad signature rejected', async () => {
  const t = await setup({ addOns: [] });
  const body = JSON.stringify({ event: 'payment_link.paid', payload: { payment_link: { entity: { notes: { ownerId: 'o1', addOnId: 'engage', creditPackId: 'c500' } } } } });
  assert.equal((await fetch(t.base + '/webhooks/razorpay', { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-razorpay-signature': 'bad' }, body })).status, 401);
  const sig = createHmac('sha256', 'dev').update(body).digest('hex');
  await fetch(t.base + '/webhooks/razorpay', { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-razorpay-signature': sig }, body });
  const o = t.db.prepare(`SELECT * FROM owners WHERE id='o1'`).get();
  assert.deepEqual([JSON.parse(o.add_ons), o.credits], [['engage'], 510]);
  t.close();
});

test('public pages: stay page, order request, guest form, review shows all ratings, referral, listing', async () => {
  const t = await setup();
  await t.call('PUT', '/api/v1/properties/p1/catalog', [{ id: 'c1', name: 'BBQ', priceInr: 2500 }]);
  const b = await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-04-01', checkOut: '2027-04-02', status: 'confirmed', guest: { name: 'R', phone: '9820000001' } });
  const tok = b.body.token;
  const page = await fetch(`${t.base}/g/${tok}`).then((r) => r.text());
  assert.match(page, /Need help/);
  assert.doesNotMatch(page, /Book now|Pay now/i);
  await fetch(`${t.base}/g/${tok}/orders`, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'item=c1&qty=2' });
  assert.equal((await t.call('GET', '/api/v1/orders')).body[0].qty, 2);
  await fetch(`${t.base}/g/${tok}/form`, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'name=John&address=London&nationality=British&idType=passport&idNumber=P1&rules=on&passportNo=P1' });
  assert.equal(JSON.parse(t.db.prepare('SELECT data_json FROM bookings WHERE id = ?').get(b.body.id).data_json).guestForm[0].formC.passportNo, 'P1');
  const low = await fetch(`${t.base}/r/${tok}`, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'stars=2&text=meh' }).then((r) => r.text());
  assert.doesNotMatch(low, /Google/);
  const listing = await fetch(`${t.base}/api/public/listings/p1`).then((r) => r.json());
  assert.equal(listing.reviews[0].stars, 2);
  assert.equal(listing.contact, 'owner_direct');
  assert.equal((await fetch(`${t.base}/g/badtoken`)).status, 404);
  t.db.prepare(`UPDATE guests SET data_json = '{"referralCode":"R10"}'`).run();
  await fetch(`${t.base}/ref/R10`, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'name=Neha&phone=9820000005' });
  assert.equal(t.db.prepare(`SELECT referral_code FROM leads WHERE name='Neha'`).get().referral_code, 'R10');
  t.close();
});

test('agent only on managed properties', async () => {
  const t = await setup({ addOns: ['managed'] });
  t.db.prepare(`INSERT INTO leads (id, owner_id, property_id, name, phone, created_at) VALUES ('l1','o1','p1','A','1',?),('l2','o1','p2','B','2',?)`).run(new Date().toISOString(), new Date().toISOString());
  assert.equal((await t.call('POST', '/api/v1/managed/calls', { leadId: 'l1', outcome: 'interested' }, 'tok-agent')).status, 201);
  assert.equal((await t.call('POST', '/api/v1/managed/calls', { leadId: 'l2', outcome: 'interested' }, 'tok-agent')).status, 403);
  assert.equal((await t.call('GET', '/api/v1/managed/calls')).body.length, 1);
  t.close();
});
