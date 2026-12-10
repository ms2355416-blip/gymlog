// وسيط (Proxy) صغير لـ FatSecret — يعمل على أي استضافة Node 18+ بعنوان IP ثابت.
// المفاتيح تُقرأ من متغيرات البيئة فقط ولا تُطبع في أي سجل:
//   FATSECRET_CLIENT_ID, FATSECRET_CLIENT_SECRET   (مطلوبان)
//   APP_TOKEN  (اختياري: إن وُجد يجب أن يرسله التطبيق في الهيدر x-app-token)
//   PORT       (اختياري، الافتراضي 8787)
const http = require('http');
const { URL } = require('url');

const ID = process.env.FATSECRET_CLIENT_ID;
const SECRET = process.env.FATSECRET_CLIENT_SECRET;
const APP_TOKEN = process.env.APP_TOKEN || '';
if (!ID || !SECRET) {
  console.error('Missing FATSECRET_CLIENT_ID / FATSECRET_CLIENT_SECRET');
  process.exit(1);
}

let tok = null, exp = 0;
async function token() {
  if (tok && Date.now() < exp - 60000) return tok;
  const r = await fetch('https://oauth.fatsecret.com/connect/token', {
    method: 'POST',
    headers: {
      Authorization: 'Basic ' + Buffer.from(ID + ':' + SECRET).toString('base64'),
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: 'grant_type=client_credentials&scope=basic',
  });
  if (!r.ok) throw new Error('token ' + r.status); // لا نطبع الرد أو المفاتيح
  const j = await r.json();
  tok = j.access_token;
  exp = Date.now() + (j.expires_in || 3600) * 1000;
  return tok;
}

// تحديد معدل بسيط لكل IP: 40 طلب/دقيقة
const hits = new Map();
function limited(ip) {
  const now = Date.now(), w = (hits.get(ip) || []).filter((t) => now - t < 60000);
  w.push(now);
  hits.set(ip, w);
  return w.length > 40;
}

// نقبل فقط القيم المعلنة لكل 100 جم/مل كي لا تختلط الوحدات (حصة/عبوة/100 جم)
const RE = /^Per (100g|100ml) - Calories: ([\d.]+)kcal \| Fat: ([\d.]+)g \| Carbs: ([\d.]+)g \| Protein: ([\d.]+)g$/i;

async function search(q) {
  const body = new URLSearchParams({ method: 'foods.search', search_expression: q, format: 'json', max_results: '30' });
  const r = await fetch('https://platform.fatsecret.com/rest/server.api', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + (await token()), 'Content-Type': 'application/x-www-form-urlencoded' },
    body,
  });
  if (!r.ok) throw new Error('search ' + r.status);
  const j = await r.json();
  let list = (j.foods && j.foods.food) || [];
  if (!Array.isArray(list)) list = [list];
  const out = [];
  for (const f of list) {
    const m = RE.exec(f.food_description || '');
    if (!m) continue;
    out.push({
      n: f.food_name + (f.brand_name ? ' — ' + f.brand_name : ''),
      k: +m[2], f: +m[3], c: +m[4], p: +m[5],
      ...(m[1].toLowerCase() === '100ml' ? { ul: 'مل' } : {}),
    });
  }
  return out;
}

http.createServer(async (req, res) => {
  const send = (code, obj) => {
    res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify(obj));
  };
  try {
    const ip = (req.headers['x-forwarded-for'] || req.socket.remoteAddress || '').split(',')[0].trim();
    if (APP_TOKEN && req.headers['x-app-token'] !== APP_TOKEN) return send(401, { error: 'unauthorized' });
    if (limited(ip)) return send(429, { error: 'rate_limited' });
    const u = new URL(req.url, 'http://x');
    if (u.pathname === '/health') return send(200, { ok: true });
    if (u.pathname === '/search') {
      const q = (u.searchParams.get('q') || '').trim().slice(0, 80);
      if (q.length < 2) return send(400, { error: 'query_too_short' });
      return send(200, { foods: await search(q) });
    }
    // الباركود في FatSecret (food.find_id_for_barcode) يتطلب خطة Premier.
    if (u.pathname === '/barcode') return send(501, { error: 'barcode_requires_premier' });
    send(404, { error: 'not_found' });
  } catch (e) {
    console.error('error:', e.message); // رسالة الخطأ فقط
    send(502, { error: 'upstream_failed' });
  }
}).listen(process.env.PORT || 8787);
