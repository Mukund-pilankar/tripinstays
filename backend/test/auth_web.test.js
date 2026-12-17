import { test } from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';
import { seed } from '../src/seed.js';
import { openDb } from '../src/db.js';

test('OTP login creates owner and token; wrong code rejected; dashboard served; CORS preflight', async () => {
  const t = await setup();
  await t.call('POST', '/api/v1/auth/otp', { phone: '9811111111' }, '');
  assert.equal((await t.call('POST', '/api/v1/auth/verify', { phone: '9811111111', code: '000000' }, '')).status, 401);
  const v = await t.call('POST', '/api/v1/auth/verify', { phone: '9811111111', code: '123456' }, '');
  assert.equal(v.status, 200);
  assert.equal((await t.call('GET', '/api/v1/subscription', undefined, v.body.token)).body.plan, 'free');
  assert.equal((await t.call('POST', '/api/v1/auth/verify', { phone: '9811111111', code: '123456' }, '')).status, 401); // one-time
  assert.match(await fetch(t.base + '/owner').then((r) => r.text()), /Owner sign in/);
  assert.equal((await fetch(t.base + '/api/v1/leads', { method: 'OPTIONS' })).status, 204);
  t.close();
});

test('seed data feeds inbox and properties', async () => {
  const db = openDb(':memory:');
  assert.equal(seed(db), true);
  assert.equal(seed(db), false);
  const { buildApp } = await import('../src/app.js');
  const app = buildApp({ db });
  await new Promise((r) => app.server.listen(0, r));
  const base = `http://127.0.0.1:${app.server.address().port}`;
  const tok = db.prepare(`SELECT token FROM staff WHERE id = 's_demo'`).get().token;
  const get = (p) => fetch(base + '/api/v1' + p, { headers: { Authorization: 'Bearer ' + tok } }).then((r) => r.json());
  const convs = await get('/wa/conversations');
  assert.deepEqual(Object.fromEntries(convs.map((c) => [c.guestName, c.messages.length])), { 'Rahul Mehta': 1, 'Amit Shah': 2 });
  assert.equal((await get('/properties')).length, 2);
  assert.equal((await get('/reports/pnl')).expenses >= 0, true);
  app.server.closeAllConnections(); app.server.close();
});
