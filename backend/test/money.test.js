import { test } from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('expenses, payouts and monthly profit', async () => {
  const t = await setup();
  await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-05-10', checkOut: '2027-05-12', status: 'confirmed', guest: { name: 'R', phone: '9820000001' }, rate: { roomRent: 20000 } });
  assert.equal((await t.call('POST', '/api/v1/expenses', { propertyId: 'p1', category: 'groceries', amount: 3000, date: '2027-05-03', note: 'ration "weekly"' })).status, 201);
  assert.equal((await t.call('POST', '/api/v1/expenses', { propertyId: 'p1', category: 'bribe', amount: 1, date: '2027-05-03' })).status, 422);
  assert.equal((await t.call('POST', '/api/v1/expenses', { propertyId: 'p1', category: 'other', amount: 1, date: '2027-05-03' }, 'tok-staff')).status, 403);
  const po = await t.call('POST', '/api/v1/payouts', { propertyId: 'p1', payee: 'Santosh', role: 'caretaker', amount: 5000, date: '2027-05-01' });
  let r = (await t.call('GET', '/api/v1/reports/pnl?month=2027-05&propertyId=p1')).body;
  assert.deepEqual([r.revenue, r.expenses, r.payouts, r.profit], [20000, 3000, 0, 17000]);
  await t.call('POST', `/api/v1/payouts/${po.body.id}/paid`);
  r = (await t.call('GET', '/api/v1/reports/pnl?month=2027-05')).body;
  assert.equal(r.profit, 12000);
  assert.equal(r.byCategory.groceries, 3000);
  assert.match((await t.call('GET', '/api/v1/reports/expenses.csv')).body, /"ration ""weekly"""/);
  t.close();
});

test('money needs Pro', async () => {
  const t = await setup({ plan: 'free', addOns: [] });
  assert.equal((await t.call('GET', '/api/v1/reports/pnl')).status, 402);
  t.close();
});
