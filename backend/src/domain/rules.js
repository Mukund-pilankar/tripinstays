import { config } from '../config.js';

/** Hour of day in the owner's time zone. */
export function localHour(date, tz = config.timeZone) {
  return Number(new Intl.DateTimeFormat('en-GB', { hour: 'numeric', hourCycle: 'h23', timeZone: tz }).format(date));
}

export const inQuietHours = (date, tz, start = config.quietStartHour, end = config.quietEndHour) => {
  const h = localHour(date, tz);
  return h >= start || h < end;
};

/** Next time outside quiet hours (checks hour by hour). */
export function nextAllowed(date, tz) {
  let t = new Date(date);
  for (let i = 0; i < 24 && inQuietHours(t, tz); i++) t = new Date(t.getTime() + 3600e3);
  return t;
}

export const windowOpen = (lastInboundAt, now = new Date()) =>
  !!lastInboundAt && now - new Date(lastInboundAt) < 24 * 3600e3;

export const isOptOut = (text) => /^\s*(stop|unsubscribe|band karo)\s*$/i.test(text ?? '');

export function normalizePhone(raw) {
  const d = String(raw).replace(/[^0-9+]/g, '');
  if (d.startsWith('+')) return d;
  if (d.length === 10) return `+91${d}`;
  if (d.length === 12 && d.startsWith('91')) return `+${d}`;
  return d;
}

/**
 * Decides whether a WhatsApp message may be sent now.
 * Returns {ok:true} | {ok:false, reason} | {ok:false, defer: Date}.
 */
export function sendDecision({ freeForm, category, guest, credits, cost, now = new Date(), tz }) {
  if (freeForm && !windowOpen(guest.last_inbound_at, now)) return { ok: false, reason: 'window_closed' };
  if (category === 'marketing') {
    if (!guest.opt_in) return { ok: false, reason: 'no_opt_in' };
    if (inQuietHours(now, tz)) return { ok: false, defer: nextAllowed(now, tz) };
  }
  if (cost > credits) return { ok: false, reason: 'low_balance' };
  return { ok: true };
}

// ---------- bookings ----------
export const blocksDates = (s) => ['tentative', 'confirmed', 'checkedIn'].includes(s);

export function overlaps(a, b) {
  return a.id !== b.id && a.property_id === b.property_id && blocksDates(b.status) &&
    (!a.unit || !b.unit || a.unit === b.unit) && a.check_in < b.check_out && b.check_in < a.check_out;
}

// ---------- GST ----------
export function financialYear(d) {
  const dt = new Date(d);
  const y = dt.getUTCMonth() >= 3 ? dt.getUTCFullYear() : dt.getUTCFullYear() - 1;
  return `${y}-${String((y + 1) % 100).padStart(2, '0')}`;
}

export function computeInvoice({ gst, taxable, placeOfSupplyState, creditNote }) {
  const registered = !!gst?.gstin;
  const kind = creditNote ? 'creditNote' : registered ? 'taxInvoice' : 'billOfSupply';
  const prefix = creditNote ? 'CN' : registered ? 'INV' : 'BOS';
  if (!registered) return { kind, prefix, taxable, cgst: 0, sgst: 0, igst: 0, total: taxable };
  const tax = Math.round((taxable * Number(gst.ratePercent)) / 100);
  const intra = placeOfSupplyState === gst.stateCode;
  const cgst = intra ? Math.floor(tax / 2) : 0;
  const sgst = intra ? tax - cgst : 0;
  const igst = intra ? 0 : tax;
  return { kind, prefix, taxable, cgst, sgst, igst, total: taxable + tax, sac: '996311' };
}

// ---------- scores ----------
export function responseMetrics(leads) {
  const total = leads.length || 1;
  const replied = leads.filter((l) => l.first_reply_at);
  const mins = replied.map((l) => (new Date(l.first_reply_at) - new Date(l.created_at)) / 60000).sort((a, b) => a - b);
  const median = mins.length ? mins[Math.floor(mins.length / 2)] : null;
  const confirmed = leads.filter((l) => l.status === 'confirmed').length;
  return { pctReplied: replied.length / total, medianFirstResponseMin: median, conversion: confirmed / total, missedLeads: leads.length - replied.length };
}

export const missedLeadValue = (missed, conversion, avgBookingValue) => Math.round(missed * conversion * avgBookingValue);

/** Same formula as the app (docs/api-phase2.md). */
export function trustScore(t) {
  const resp = t.medianResponseMin <= 15 ? 1 : t.medianResponseMin >= 240 ? 0 : 1 - (t.medianResponseMin - 15) / 225;
  const parts = {
    replyRate: Math.round(25 * t.replyRate),
    responseTime: Math.round(20 * resp),
    rating: Math.round(25 * (t.rating / 5)),
    reviewCount: Math.round(10 * (Math.min(t.reviewCount, 50) / 50)),
    verification: (t.propertyVerified ? 5 : 0) + (t.ownerVerified ? 5 : 0),
    cancellations: Math.round(10 * (1 - Math.min(t.cancellationRate * 5, 1))),
  };
  return { score: Math.min(100, Object.values(parts).reduce((a, b) => a + b, 0)), parts };
}

export const canAccessProperty = (staff, propertyId, property) => {
  if (staff.role === 'owner' || staff.role === 'manager') return true;
  if (staff.role === 'tripInStaysAgent') return !!property?.managed;
  return JSON.parse(staff.property_ids || '[]').includes(propertyId);
};
