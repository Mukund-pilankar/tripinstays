// Tiny router on node:http. Routes like 'GET /api/v1/bookings/:id'.
export class Router {
  routes = [];
  on(method, pattern, ...handlers) {
    const keys = [];
    const re = new RegExp('^' + pattern.replace(/:(\w+)/g, (_, k) => (keys.push(k), '([^/]+)')) + '$');
    this.routes.push({ method, re, keys, handlers });
  }
  async handle(req, res, ctx) {
    const url = new URL(req.url, 'http://x');
    for (const r of this.routes) {
      const m = r.method === req.method && url.pathname.match(r.re);
      if (!m) continue;
      req.params = Object.fromEntries(r.keys.map((k, i) => [k, decodeURIComponent(m[i + 1])]));
      req.query = Object.fromEntries(url.searchParams);
      req.raw = await readBody(req);
      try { req.body = req.raw.length && /json/.test(req.headers['content-type'] ?? '') ? JSON.parse(req.raw) : {}; } catch { return send(res, 400, { error: 'bad_json' }); }
      try {
        for (const h of r.handlers) { if ((await h(req, res, ctx)) === false || res.writableEnded) return; }
      } catch (e) {
        return send(res, e.status ?? 500, { error: e.code ?? 'server_error', message: e.status ? e.message : undefined });
      }
      return;
    }
    send(res, 404, { error: 'not_found' });
  }
}

const readBody = (req) => new Promise((ok) => { const c = []; req.on('data', (d) => c.push(d)); req.on('end', () => ok(Buffer.concat(c))); });

export function send(res, status, body, type = 'application/json') {
  if (res.writableEnded) return;
  const out = type === 'application/json' ? JSON.stringify(body) : body;
  res.writeHead(status, { 'Content-Type': type, 'X-Content-Type-Options': 'nosniff' });
  res.end(out);
}

export class HttpError extends Error {
  constructor(status, code, message) { super(message ?? code); this.status = status; this.code = code; }
}
