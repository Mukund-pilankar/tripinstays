<?php /** Owner tools page. $section, $apiToken from OwnerToolsController. */ ?>
<style>
.oa-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:12px;margin-bottom:14px}
.oa-big{font-size:1.5rem;font-weight:700;color:#002D62}
.oa-row{display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.oa-row>.form-control,.oa-row>.form-select{width:auto;flex:1 1 150px}
.oa-err{color:#c0392b;margin:6px 0 0}
</style>
<div id="oaApp"><div class="op-card p-4 text-muted">Loading…</div></div>
<script>
(() => {
const API = <?= json_encode(url('ownerapi/api/v1')) ?>, TOK = <?= json_encode($apiToken) ?>, SECTION = <?= json_encode($section) ?>;
const $ = (s) => document.querySelector(s);
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => '&#' + c.charCodeAt(0) + ';');
const inr = (n) => '₹' + Number(n || 0).toLocaleString('en-IN');
const today = new Date().toISOString().slice(0, 10);
async function api(path, opts = {}) {
  const r = await fetch(API + path, { ...opts, headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + TOK }, body: opts.body ? JSON.stringify(opts.body) : undefined });
  if (r.status === 401) { location.reload(); throw new Error('Session expired'); }
  const ct = r.headers.get('content-type') || '';
  const data = ct.includes('json') ? await r.json() : await r.text();
  if (!r.ok) throw new Error(data.error || r.status);
  return data;
}
const card = (inner, cls = '') => `<div class="op-card p-3 mb-3 ${cls}">${inner}</div>`;
const table = (head, rows, empty) => `<div class="table-responsive"><table class="table align-middle mb-0"><thead><tr>${head.map((h) => `<th>${h}</th>`).join('')}</tr></thead><tbody>${rows.join('') || `<tr><td colspan="${head.length}" class="text-muted">${empty}</td></tr>`}</tbody></table></div>`;
const btn = (id, label, kind = 'primary') => `<button type="button" class="op-btn op-btn-${kind} op-btn-sm" id="${id}">${label}</button>`;
const opts = (ps) => ps.map((p) => `<option value="${esc(p.id)}">${esc(p.name)}</option>`).join('');
const stat = (k, v) => `<div class="op-card p-3"><div class="oa-big">${esc(v)}</div><div class="text-muted small">${k}</div></div>`;

const views = {
  async bookings() {
    const [bs, ps] = await Promise.all([api('/bookings'), api('/properties')]);
    const due = bs.reduce((s, b) => s + Math.max(0, b.amount - b.paid), 0);
    return `<div class="oa-grid">${stat('Upcoming stays', bs.filter((b) => b.check_out >= today && b.status !== 'cancelled').length)}${stat('Balance due from guests', inr(due))}</div>`
      + card(`<h5>Record a booking</h5><div class="oa-row"><select class="form-select" id="bp">${opts(ps)}</select><input class="form-control" id="bn" placeholder="Guest name"><input class="form-control" id="bph" placeholder="Guest mobile">
        <input class="form-control" id="bi" type="date"><input class="form-control" id="bo" type="date"><input class="form-control" id="br" type="number" placeholder="Total ₹">${btn('bsave', 'Save')}</div><p id="be" class="oa-err"></p>`)
      + card(table(['Guest', 'Property', 'Dates', 'Status', 'Total', 'Paid', ''], bs.map((b) => `<tr><td>${esc(b.guest_name)}<div class="small text-muted">${esc(b.guest_phone ?? '')}</div></td><td>${esc(b.property)}</td>
        <td>${esc(b.check_in)} → ${esc(b.check_out)}</td><td><select class="form-select form-select-sm" data-bstatus="${esc(b.id)}">${['tentative', 'confirmed', 'checkedIn', 'checkedOut', 'cancelled', 'noShow'].map((s) => `<option ${s === b.status ? 'selected' : ''}>${s}</option>`).join('')}</select></td>
        <td>${inr(b.amount)}</td><td>${inr(b.paid)}</td><td><button class="op-btn op-btn-outline op-btn-sm" data-pay="${esc(b.id)}">Record payment</button></td></tr>`), 'No bookings yet'));
  },
  async money() {
    const month = today.slice(0, 7);
    const [p, ex, ps] = await Promise.all([api('/reports/pnl?month=' + month), api('/expenses'), api('/properties')]);
    return `<div class="oa-grid">${stat('Collected · ' + month, inr(p.income))}${stat('Expenses · ' + month, inr(p.expenses))}${stat('Profit · ' + month, inr(p.profit))}</div>`
      + card(`<h5>Add expense</h5><div class="oa-row"><select class="form-select" id="xp"><option value="">All properties</option>${opts(ps)}</select>
        <select class="form-select" id="xc">${[['cleaning','Cleaning'],['laundry','Laundry'],['utilities','Electricity & water'],['salaries','Staff salaries'],['maintenance','Repairs'],['groceries','Groceries'],['marketing','Marketing'],['taxes','Taxes'],['rent','Rent'],['other','Other']].map(([v, l]) => `<option value="${v}">${l}</option>`).join('')}</select>
        <input class="form-control" id="xa" type="number" placeholder="Amount ₹"><input class="form-control" id="xd" type="date" value="${today}"><input class="form-control" id="xn" placeholder="Note">${btn('xsave', 'Add')}</div><p id="xe" class="oa-err"></p>`)
      + card(`<div class="d-flex justify-content-between align-items-center mb-2"><h5 class="m-0">Expenses</h5>${btn('csv', 'Export CSV', 'outline')}</div>`
        + table(['Date', 'Category', 'Amount', 'Note', ''], ex.map((e) => `<tr><td>${esc(e.date)}</td><td>${esc(e.category)}</td><td>${inr(e.amount)}</td><td>${esc(e.note)}</td><td><button class="op-btn op-btn-ghost op-btn-sm" data-delx="${esc(e.id)}">Delete</button></td></tr>`), 'No expenses yet'));
  },
  async tasks() {
    const ts = await api('/tasks');
    return card(`<div class="oa-row"><input class="form-control" id="tt" placeholder="Task, e.g. Deep clean before Friday"><input class="form-control" id="td" type="date">${btn('tsave', 'Add task')}</div>`)
      + card(table(['Task', 'Due', 'Done'], ts.map((t) => `<tr><td>${esc(t.title)}</td><td>${esc(t.due ?? '')}</td><td><input class="form-check-input" type="checkbox" data-task="${esc(t.id)}" ${t.status === 'done' ? 'checked' : ''}></td></tr>`), 'No tasks yet'));
  },
  async messages() {
    const [cfg, nums, cs, fus, leads] = await Promise.all([api('/wa/config'), api('/wa/numbers'), api('/wa/conversations'), api('/followups'), api('/leads')]);
    const sel = new URLSearchParams(location.search).get('chat') || (cs[0] && cs[0].guest_phone) || '';
    const thread = sel ? await api('/wa/conversations/' + encodeURIComponent(sel)) : [];
    const conv = cs.find((c) => c.guest_phone === sel);
    const lead = conv && conv.lead_id ? leads.find((l) => String(l.id) === String(conv.lead_id)) : null;
    const now = new Date().toISOString().slice(0, 16).replace('T', ' ');
    const fuCard = card(`<h5>Follow-ups due</h5>` + table(['When', 'Guest', 'Note', 'Status', ''], fus.map((f) => `<tr class="${f.due_at <= now ? 'table-warning' : ''}"><td>${esc(f.due_at.slice(0, 16))}</td>
        <td><a href="?chat=${encodeURIComponent('91' + String(f.guest_mobile).slice(-10))}">${esc(f.guest_name)}</a></td><td>${esc(f.note ?? '')}${f.auto_text ? `<div class="small text-muted">Auto: ${esc(f.auto_text)}</div>` : ''}</td>
        <td>${f.status === 'manual' ? '<span class="op-badge op-badge-pending">Do it yourself (24h window closed)</span>' : 'Scheduled'}</td><td><button class="op-btn op-btn-outline op-btn-sm" data-fudone="${esc(f.id)}">Done</button></td></tr>`), 'Nothing due. Add follow-ups from a chat.'));
    const leadBox = !sel ? '' : lead ? `<div class="border rounded-3 p-2 mb-2" style="background:#F3F7FB"><div class="oa-row"><strong>Lead #${esc(lead.id)}</strong>
        <select class="form-select form-select-sm" id="lstat" style="max-width:150px">${['new', 'contacted', 'closed'].map((s) => `<option ${s === lead.status ? 'selected' : ''}>${s}</option>`).join('')}</select>
        <input class="form-control form-control-sm" id="lnote" placeholder="Notes" value="${esc(lead.notes ?? '')}"><button class="op-btn op-btn-outline op-btn-sm" id="lsave" data-lead="${esc(lead.id)}">Save</button></div>
        <div class="oa-row mt-2"><input class="form-control form-control-sm" type="datetime-local" id="fdue"><input class="form-control form-control-sm" id="fnote" placeholder="Follow-up note, e.g. call back">
        <input class="form-control form-control-sm" id="fauto" placeholder="Optional auto WhatsApp message"><button class="op-btn op-btn-primary op-btn-sm" id="fadd" data-lead="${esc(lead.id)}">Add follow-up</button></div><p id="fe" class="oa-err"></p></div>`
      : `<div class="mb-2">${btn('lmake', '<i class="bi bi-person-plus"></i> Save as lead')}<span id="le" class="oa-err ms-2"></span></div>`;
    const connect = cfg.ready ? btn('waconnect', '<i class="bi bi-whatsapp"></i> Connect WhatsApp Business') : '<span class="text-muted small">WhatsApp connection is being set up by TripInStays.</span>';
    return card(`<div class="d-flex flex-wrap justify-content-between align-items-center gap-2"><div><h5 class="m-0">Your WhatsApp numbers</h5>
        <div class="small text-muted">Keep using the WhatsApp Business app on your phone. Chats also show here.</div></div>${nums.length < 5 ? connect : ''}</div>
        ${nums.map((n) => `<div class="d-flex justify-content-between border-top mt-2 pt-2"><span><i class="bi bi-check-circle-fill text-success"></i> ${esc(n.display_phone || n.phone_number_id)} ${esc(n.verified_name ?? '')}</span>
        <button class="op-btn op-btn-ghost op-btn-sm" data-unlink="${esc(n.id)}">Disconnect</button></div>`).join('')}<p id="wae" class="oa-err"></p>`)
      + fuCard + `<div class="row g-3"><div class="col-md-4">${card(cs.map((c) => `<a class="d-block py-2 border-bottom text-decoration-none ${c.guest_phone === sel ? 'fw-bold' : ''}" href="?chat=${encodeURIComponent(c.guest_phone)}">
          ${esc(c.guest_name || c.guest_phone)}<div class="small text-muted">${esc(c.guest_phone)} · ${esc(c.last_at)}</div></a>`).join('') || '<span class="text-muted">No chats yet.</span>')}
        ${card(`<div class="small mb-1">New chat</div><div class="oa-row"><input class="form-control" id="mp" placeholder="Guest mobile"></div>`)}</div>
        <div class="col-md-8">${card(`${leadBox}<div style="max-height:55vh;overflow:auto" id="oaThread">${thread.map((m) => `<div class="d-flex ${m.outgoing == 1 ? 'justify-content-end' : ''} mb-2"><div class="p-2 rounded-3" style="max-width:75%;background:${m.outgoing == 1 ? '#DCE8F4' : '#fff'};border:1px solid #D5E0EC">
          ${esc(m.text)}<div class="small text-muted text-end">${esc(m.created_at)} ${m.outgoing == 1 ? esc(m.status) : ''}</div></div></div>`).join('') || '<span class="text-muted">Pick a chat, or enter a mobile number to start one.</span>'}</div>
          <div class="oa-row mt-2"><input class="form-control" id="mt" placeholder="Type a reply"><button type="button" class="op-btn op-btn-primary op-btn-sm" id="msend" data-to="${esc(sel)}">Send</button></div><p id="me" class="oa-err"></p>`)}</div></div>`;
  },
  async calendar() {
    const [fs, ps] = await Promise.all([api('/ical-feeds'), api('/properties')]);
    return card(`<h5>Add a calendar link</h5><p class="text-muted small">Paste the iCal export link from Airbnb, Booking.com or MakeMyTrip. No guest details are stored.</p>
        <div class="oa-row"><select class="form-select" id="cp">${opts(ps)}</select><input class="form-control" id="cn" placeholder="Airbnb"><input class="form-control" id="cu" placeholder="https://…ics">${btn('csave', 'Add')}${btn('csync', 'Sync now', 'outline')}</div><p id="ce" class="oa-err"></p>`)
      + card(table(['Calendar', 'Last sync', 'Blocked stays', 'Error'], fs.map((f) => `<tr><td>${esc(f.name)}</td><td>${esc(f.last_sync ?? '—')}</td><td>${esc(f.blocked)}</td><td class="text-danger">${esc(f.error ?? '')}</td></tr>`), 'No calendars added yet'));
  },
  async reviews() {
    const rs = await api('/reviews');
    return rs.map((r) => card(`<div class="d-flex justify-content-between"><strong>${esc(r.guest_name)}</strong><span class="text-warning">${'★'.repeat(r.stars)}${'☆'.repeat(5 - r.stars)}</span></div>
      <div class="small text-muted">${esc(r.property)} · ${esc(r.created_at)}</div><p class="my-2">${esc(r.text)}</p>${r.owner_reply ? `<p class="small"><strong>Your reply:</strong> ${esc(r.owner_reply)}</p>` : ''}
      <button class="op-btn op-btn-outline op-btn-sm" data-reply="${esc(r.id)}">${r.owner_reply ? 'Edit reply' : 'Reply'}</button>`)).join('') || card('<span class="text-muted">No approved reviews yet.</span>');
  },
};

const on = (id, fn) => { const el = $(id); if (el) el.onclick = fn; };
async function render() {
  try { $('#oaApp').innerHTML = await views[SECTION](); } catch (x) { $('#oaApp').innerHTML = card(`<span class="text-danger">${esc(x.message)}</span>`); return; }
  const act = (errId, p) => p.then(render, (x) => { $(errId).textContent = x.message; });
  document.querySelectorAll('[data-bstatus]').forEach((s) => s.onchange = () => api('/bookings/' + s.dataset.bstatus, { method: 'PATCH', body: { status: s.value } }));
  document.querySelectorAll('[data-task]').forEach((c) => c.onchange = () => api('/tasks/' + c.dataset.task, { method: 'PATCH', body: { status: c.checked ? 'done' : 'open' } }));
  document.querySelectorAll('[data-delx]').forEach((b) => b.onclick = () => confirm('Delete this expense?') && api('/expenses/' + b.dataset.delx, { method: 'DELETE' }).then(render));
  document.querySelectorAll('[data-pay]').forEach((b) => b.onclick = async () => {
    const amount = prompt('Amount you received (₹). This only records it.'); if (!amount) return;
    await api('/bookings/' + b.dataset.pay + '/payments', { method: 'POST', body: { amount: Number(amount), method: 'upi' } }); render();
  });
  document.querySelectorAll('[data-reply]').forEach((b) => b.onclick = async () => {
    const reply = prompt('Your reply'); if (!reply) return;
    await api('/reviews/' + b.dataset.reply + '/reply', { method: 'POST', body: { reply } }); render();
  });
  on('#bsave', () => act('#be', api('/bookings', { method: 'POST', body: { propertyId: $('#bp').value, guestName: $('#bn').value, guestPhone: $('#bph').value, checkIn: $('#bi').value, checkOut: $('#bo').value, amount: Number($('#br').value || 0) } })));
  on('#xsave', () => act('#xe', api('/expenses', { method: 'POST', body: { propertyId: $('#xp').value || null, category: $('#xc').value, amount: Number($('#xa').value), date: $('#xd').value, note: $('#xn').value } })));
  on('#tsave', () => api('/tasks', { method: 'POST', body: { title: $('#tt').value, due: $('#td').value || null } }).then(render));
  on('#csave', () => act('#ce', api('/ical-feeds', { method: 'POST', body: { propertyId: $('#cp').value, name: $('#cn').value || 'Calendar', url: $('#cu').value } })));
  on('#csync', () => api('/ical-feeds/sync', { method: 'POST' }).then(render));
  on('#msend', async () => {
    const to = ($('#mp') && $('#mp').value) || $('#msend').dataset.to;
    try { const r = await api('/wa/send', { method: 'POST', body: { guestPhone: to, text: $('#mt').value } }); if (r.whatsappLink) window.open(r.whatsappLink, '_blank'); history.replaceState(null, '', '?chat=' + encodeURIComponent(String(to).replace(/\D/g, ''))); render(); }
    catch (x) { $('#me').textContent = x.message; }
  });
  const th = $('#oaThread'); if (th) th.scrollTop = th.scrollHeight;
  document.querySelectorAll('[data-unlink]').forEach((b) => b.onclick = () => confirm('Disconnect this number from TripInStays? Your WhatsApp app keeps working.') && api('/wa/numbers/' + b.dataset.unlink, { method: 'DELETE' }).then(render));
  on('#waconnect', waConnect);
  document.querySelectorAll('[data-fudone]').forEach((b) => b.onclick = () => api('/followups/' + b.dataset.fudone, { method: 'PATCH', body: { status: 'done' } }).then(render));
  const chat = new URLSearchParams(location.search).get('chat') || ($('#msend') && $('#msend').dataset.to);
  on('#lmake', () => api('/wa/conversations/' + encodeURIComponent(chat) + '/lead', { method: 'POST', body: {} }).then(render, (x) => { $('#le').textContent = x.message; }));
  on('#lsave', () => api('/leads/' + $('#lsave').dataset.lead, { method: 'PATCH', body: { status: $('#lstat').value, notes: $('#lnote').value } }).then(render));
  on('#fadd', () => api('/leads/' + $('#fadd').dataset.lead + '/followups', { method: 'POST', body: { dueAt: $('#fdue').value.replace('T', ' '), note: $('#fnote').value, autoText: $('#fauto').value } }).then(render, (x) => { $('#fe').textContent = x.message; }));
  on('#csv', async () => { const t = await api('/reports/expenses.csv'); const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([t], { type: 'text/csv' })); a.download = 'expenses.csv'; a.click(); });
}
async function waConnect() {
  const cfg = await api('/wa/config');
  let session = {};
  window.addEventListener('message', (ev) => {
    if (!/facebook\.com$/.test(new URL(ev.origin).hostname)) return;
    try { const d = JSON.parse(ev.data); if (d.type === 'WA_EMBEDDED_SIGNUP' && d.data) session = d.data; } catch (_) {}
  });
  await new Promise((res) => {
    if (window.FB) return res();
    window.fbAsyncInit = () => { FB.init({ appId: cfg.appId, autoLogAppEvents: true, xfbml: false, version: cfg.graphVersion }); res(); };
    const sc = document.createElement('script'); sc.src = 'https://connect.facebook.net/en_US/sdk.js'; sc.async = true; sc.crossOrigin = 'anonymous'; document.body.appendChild(sc);
  });
  FB.login((resp) => {
    const code = resp && resp.authResponse && resp.authResponse.code;
    if (!code) { $('#wae').textContent = 'Signup was cancelled.'; return; }
    setTimeout(() => api('/wa/connect', { method: 'POST', body: { code, wabaId: session.waba_id, phoneNumberId: session.phone_number_id } }).then(render, (x) => { $('#wae').textContent = x.message; }), 800);
  }, { config_id: cfg.configId, response_type: 'code', override_default_response_type: true, extras: { setup: {}, featureType: 'whatsapp_business_app_onboarding', sessionInfoVersion: '3' } });
}
render();
})();
</script>
