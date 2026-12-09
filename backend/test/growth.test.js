import { test } from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('source conversion and listing completeness', async () => {
  const t = await setup();
  const ins = t.db.prepare(`INSERT INTO leads (id, owner_id, property_id, name, phone, source, status, created_at) VALUES (?, 'o1', 'p1', 'n', 'p', ?, ?, '2026-12-01')`);
  ins.run('a', 'portal', 'fresh'); ins.run('b', 'portal', 'confirmed'); ins.run('c', 'referral', 'confirmed');
  const s = (await t.call('GET', '/api/v1/growth/sources')).body;
  assert.deepEqual(s.map((x) => [x.source, x.conversion]), [['referral', 1], ['portal', 0.5]]);
  await t.call('PUT', '/api/v1/properties/p1/price-breakdown', { baseRate: 1 });
  const l = (await t.call('GET', '/api/v1/growth/listing/p1')).body;
  assert.equal(l.score, 15);
  assert.ok(l.missing.includes('video'));
  t.close();
});
