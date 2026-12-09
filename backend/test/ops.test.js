import { test } from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('checkout creates turnover task; maintenance cost becomes expense; staff sees only own', async () => {
  const t = await setup();
  const b = await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-06-01', checkOut: '2027-06-02', status: 'checkedIn', guest: { name: 'R', phone: '9820000001' } });
  await t.call('PATCH', `/api/v1/bookings/${b.body.id}`, { status: 'checkedOut' });
  await t.call('PATCH', `/api/v1/bookings/${b.body.id}`, { status: 'checkedOut' });
  const tasks = (await t.call('GET', '/api/v1/tasks')).body;
  assert.equal(tasks.filter((x) => x.kind === 'housekeeping').length, 1);
  assert.equal(tasks[0].checklist.length, 8);
  const r = await t.call('PATCH', `/api/v1/tasks/${tasks[0].id}`, { toggle: 0 });
  assert.equal(r.body.status, 'inProgress');
  const m = await t.call('POST', '/api/v1/tasks', { propertyId: 'p1', kind: 'maintenance', title: 'Fix pump', due: '2027-06-03', cost: 1800, assignee: 'someone-else' });
  await t.call('PATCH', `/api/v1/tasks/${m.body.id}`, { status: 'done' });
  assert.equal(t.db.prepare(`SELECT amount FROM expenses WHERE id = ?`).get(`ex_${m.body.id}`).amount, 1800);
  assert.equal((await t.call('GET', '/api/v1/tasks', undefined, 'tok-staff')).body.some((x) => x.id === m.body.id), false);
  assert.equal((await t.call('POST', '/api/v1/tasks', { propertyId: 'p1', kind: 'staff', title: 'x', due: '2027-06-03' }, 'tok-staff')).status, 403);
  t.close();
});
