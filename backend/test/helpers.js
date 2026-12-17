import { buildApp } from '../src/app.js';
import { openDb } from '../src/db.js';

export async function setup({ plan = 'pro', addOns = ['grow'] } = {}) {
  const app = buildApp({ db: openDb(':memory:') });
  const { db } = app;
  db.prepare(`INSERT INTO owners (id, name, plan, add_ons, credits, upi_id, gst_json) VALUES ('o1','Owner',?,?,10,'owner@upi',?)`)
    .run(plan, JSON.stringify(addOns), JSON.stringify({ gstin: '27AAA', stateCode: '27', ratePercent: 12 }));
  db.prepare(`INSERT INTO staff (id, owner_id, name, role, token, property_ids) VALUES ('s1','o1','Owner','owner','tok-owner','[]'),('s2','o1','Staff','staff','tok-staff','["p1"]'),('s3','o1','Agent','tripInStaysAgent','tok-agent','[]')`).run();
  db.prepare(`INSERT INTO properties (id, owner_id, name, code, state_code, managed, caretaker_phone, public_token, google_review_url) VALUES ('p1','o1','Lonavala Villa','P1','27',1,'+919800000010','pt1','https://g.page/x'),('p2','o1','Alibaug Cottage','P2','27',0,'+919800000011','pt2',null)`).run();
  db.prepare(`INSERT INTO wa_numbers (id, owner_id, phone_number_id) VALUES ('n1','o1','PNID')`).run();
  await new Promise((r) => app.server.listen(0, r));
  const base = `http://127.0.0.1:${app.server.address().port}`;
  const call = async (method, path, body, tok = 'tok-owner', type = 'application/json') => {
    const r = await fetch(base + path, { method, headers: { Authorization: `Bearer ${tok}`, 'Content-Type': type }, body: body === undefined ? undefined : type === 'application/json' ? JSON.stringify(body) : body });
    const ct = r.headers.get('content-type') ?? '';
    return { status: r.status, body: ct.includes('json') ? await r.json() : await r.text() };
  };
  return { ...app, base, call, close: () => { app.server.closeAllConnections(); app.server.close(); } };
}
