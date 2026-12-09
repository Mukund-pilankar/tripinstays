import { test } from 'node:test';
import assert from 'node:assert/strict';
import { computeInvoice, financialYear, inQuietHours, overlaps, sendDecision, trustScore, isOptOut, missedLeadValue } from '../src/domain/rules.js';
import { encrypt, decrypt, maskId, signUrl, verifySignedUrl } from '../src/domain/secure.js';
import { simplePdf } from '../src/domain/pdf.js';

test('quiet hours in IST', () => {
  assert.equal(inQuietHours(new Date('2026-12-09T17:00:00Z'), 'Asia/Kolkata'), true); // 22:30 IST
  assert.equal(inQuietHours(new Date('2026-12-09T06:00:00Z'), 'Asia/Kolkata'), false); // 11:30 IST
});
test('send decision', () => {
  const now = new Date('2026-12-09T06:00:00Z');
  assert.deepEqual(sendDecision({ freeForm: true, guest: { last_inbound_at: '2026-12-07T00:00:00Z' }, credits: 0, cost: 0, now, tz: 'Asia/Kolkata' }), { ok: false, reason: 'window_closed' });
  assert.equal(sendDecision({ category: 'marketing', guest: { opt_in: 0 }, credits: 9, cost: 1, now, tz: 'Asia/Kolkata' }).reason, 'no_opt_in');
  assert.equal(sendDecision({ category: 'marketing', guest: { opt_in: 1 }, credits: 0, cost: 1, now, tz: 'Asia/Kolkata' }).reason, 'low_balance');
  assert.ok(sendDecision({ category: 'marketing', guest: { opt_in: 1 }, credits: 5, cost: 1, now: new Date('2026-12-09T17:00:00Z'), tz: 'Asia/Kolkata' }).defer);
  assert.equal(isOptOut(' STOP '), true);
});
test('overlaps and GST', () => {
  const a = { id: 'a', property_id: 'p', check_in: '2026-12-10', check_out: '2026-12-12', status: 'confirmed' };
  assert.equal(overlaps({ ...a, id: 'b', check_in: '2026-12-11', check_out: '2026-12-13' }, a), true);
  assert.equal(overlaps({ ...a, id: 'b', check_in: '2026-12-12', check_out: '2026-12-13' }, a), false);
  assert.equal(financialYear('2027-03-31'), '2026-27');
  assert.equal(financialYear('2027-04-01'), '2027-28');
  const g = { gstin: 'X', stateCode: '27', ratePercent: 12 };
  assert.deepEqual([computeInvoice({ gst: g, taxable: 10000, placeOfSupplyState: '27' }).cgst, computeInvoice({ gst: g, taxable: 10000, placeOfSupplyState: '29' }).igst], [600, 1200]);
  assert.equal(computeInvoice({ gst: null, taxable: 10000 }).kind, 'billOfSupply');
});
test('scores', () => {
  assert.equal(trustScore({ replyRate: 1, medianResponseMin: 10, rating: 5, reviewCount: 60, propertyVerified: true, ownerVerified: true, cancellationRate: 0 }).score, 100);
  assert.equal(missedLeadValue(10, 0.2, 10000), 20000);
});
test('crypto, masking, signed urls, pdf', () => {
  assert.equal(decrypt(encrypt(Buffer.from('secret'))).toString(), 'secret');
  assert.equal(maskId('aadhaar', '123456789012'), 'XXXX XXXX 9012');
  const u = new URL(signUrl('/files/id/x'), 'http://h');
  assert.equal(verifySignedUrl('/files/id/x', u.searchParams.get('exp'), u.searchParams.get('sig')), true);
  assert.equal(verifySignedUrl('/files/id/y', u.searchParams.get('exp'), u.searchParams.get('sig')), false);
  assert.equal(verifySignedUrl('/files/id/x', '1', u.searchParams.get('sig')), false);
  assert.ok(simplePdf('T', ['a']).toString('latin1').startsWith('%PDF-1.4'));
});
