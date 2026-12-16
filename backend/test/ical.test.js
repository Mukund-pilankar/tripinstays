import { test } from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';
import { parseIcal, exportIcal } from '../src/domain/ical.js';
import { syncIcalFeeds } from '../src/jobs.js';

const feed = 'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:air-1\r\nDTSTART;VALUE=DATE:20270801\r\nDTEND;VALUE=DATE:20270804\r\nSUMMARY:Reserved\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n';

test('parse and export', () => {
  assert.deepEqual(parseIcal(feed), [{ uid: 'air-1', start: '2027-08-01', end: '2027-08-04' }]);
  const out = exportIcal('Villa', [{ id: 'b1', check_in: '2027-08-10', check_out: '2027-08-12' }]);
  assert.match(out, /DTSTART;VALUE=DATE:20270810/);
  assert.deepEqual(parseIcal(out).map((e) => [e.start, e.end]), [['2027-08-10', '2027-08-12']]);
});

test('OTA feed blocks direct booking; export hides guest details; bad link recorded', async () => {
  const t = await setup();
  assert.equal((await t.call('POST', '/api/v1/ical-feeds', { propertyId: 'p1', name: 'Airbnb', url: 'http://x/a.ics' })).status, 422);
  await t.call('POST', '/api/v1/ical-feeds', { propertyId: 'p1', name: 'Airbnb', url: 'https://airbnb.example/a.ics' });
  await t.call('POST', '/api/v1/ical-feeds', { propertyId: 'p1', name: 'Booking', url: 'https://booking.example/b.ics' });
  await syncIcalFeeds(t.db, async (u) => (u.includes('airbnb') ? { ok: true, text: async () => feed } : { ok: false, status: 404 }));
  const feeds = (await t.call('GET', '/api/v1/ical-feeds')).body;
  assert.deepEqual(feeds.map((f) => [f.name, f.blocked, f.error]), [['Airbnb', 1, null], ['Booking', 0, 'Link returned 404']]);
  assert.equal((await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-08-03', checkOut: '2027-08-05', status: 'confirmed', guest: { name: 'R', phone: '9820000001' } })).status, 409);
  assert.equal((await t.call('POST', '/api/v1/bookings', { propertyId: 'p1', checkIn: '2027-08-04', checkOut: '2027-08-05', status: 'confirmed', guest: { name: 'Rahul', phone: '9820000001' } })).status, 201);
  const ics = await fetch(`${t.base}/ical/pt1.ics`).then((r) => r.text());
  assert.match(ics, /DTSTART;VALUE=DATE:20270804/);
  assert.doesNotMatch(ics, /Rahul|9820/);
  t.close();
});
