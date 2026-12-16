// Minimal RFC 5545 support: export blocking bookings, parse OTA feeds into blocked ranges.
const fold = (line) => line.match(/.{1,74}/g).join('\r\n ');
const dt = (iso) => iso.slice(0, 10).replaceAll('-', '');

export function exportIcal(propertyName, bookings) {
  const lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//TripInStays//Owner Calendar//EN', 'CALSCALE:GREGORIAN', `X-WR-CALNAME:${propertyName}`];
  for (const b of bookings) {
    // No guest names or contact details are shared with OTAs.
    lines.push('BEGIN:VEVENT', `UID:${b.id}@tripinstays.com`, `DTSTAMP:${dt(new Date().toISOString())}T000000Z`,
      `DTSTART;VALUE=DATE:${dt(b.check_in)}`, `DTEND;VALUE=DATE:${dt(b.check_out)}`, 'SUMMARY:Not available', 'END:VEVENT');
  }
  lines.push('END:VCALENDAR');
  return lines.map(fold).join('\r\n') + '\r\n';
}

/** Returns [{uid, start:'YYYY-MM-DD', end:'YYYY-MM-DD'}] for each VEVENT; unfolds continuation lines. */
export function parseIcal(text) {
  const lines = String(text).replace(/\r?\n[ \t]/g, '').split(/\r?\n/);
  const out = [];
  let cur = null;
  const day = (v) => { const m = v.match(/(\d{4})(\d{2})(\d{2})/); return m ? `${m[1]}-${m[2]}-${m[3]}` : null; };
  for (const l of lines) {
    if (l === 'BEGIN:VEVENT') cur = {};
    else if (l === 'END:VEVENT') { if (cur?.start) out.push({ uid: cur.uid ?? `${cur.start}-${cur.end}`, start: cur.start, end: cur.end ?? cur.start }); cur = null; }
    else if (cur) {
      const [k, ...rest] = l.split(':');
      const v = rest.join(':');
      const key = k.split(';')[0];
      if (key === 'UID') cur.uid = v;
      if (key === 'DTSTART') cur.start = day(v);
      if (key === 'DTEND') cur.end = day(v);
    }
  }
  return out;
}
