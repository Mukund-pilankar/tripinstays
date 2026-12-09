import { test } from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('accepting an order reserves stock, adds to booking total, and feeds the prep list', async () => {
  const t = await setup();
  await t.call('PUT', '/api/v1/stock/k1', { propertyId: 'p1', name: 'Mattress', qty: 2 });
  await t.call('PUT', '/api/v1/properties/p1/catalog', [{ id: 'c1', name: 'Mattress', priceInr: 300, stockId: 'k1' }, { id: 'c2', name: 'Fish', priceInr: 500, available: false }]);
  const b = await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-07-01', checkOut: '2027-07-02', status: 'confirmed', guest: { name: 'R', phone: '9820000001' }, rate: { roomRent: 1000 } });
  const post = (body) => fetch(`${t.base}/g/${b.body.token}/orders`, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body });
  await post('item=c1&qty=2');
  await post('item=c1&qty=1');
  assert.equal((await post('item=c2&qty=1')).status, 409);
  const [o1, o2] = (await t.call('GET', '/api/v1/orders')).body;
  assert.equal((await t.call('PATCH', `/api/v1/orders/${o1.id}`, { status: 'accepted' })).status, 200);
  assert.equal((await t.call('PATCH', `/api/v1/orders/${o2.id}`, { status: 'accepted' })).status, 409);
  const stock = (await t.call('GET', '/api/v1/stock')).body[0];
  assert.deepEqual([stock.qty, stock.low], [0, 1]);
  assert.equal(JSON.parse(t.db.prepare('SELECT data_json FROM bookings WHERE id = ?').get(b.body.id).data_json).total, 1600);
  assert.deepEqual((await t.call('GET', '/api/v1/kitchen/prep')).body, [{ item: 'Mattress', qty: 2 }]);
  await t.call('PATCH', `/api/v1/orders/${o1.id}`, { status: 'declined' });
  assert.equal((await t.call('GET', '/api/v1/stock')).body[0].qty, 2);
  t.close();
});
