// Cloudflare Worker: المفتاح في secret اسمه TAVILY_KEY
// حد تقريبي: 10 طلبات في الدقيقة لكل IP (في ذاكرة النسخة الواحدة بس، مش ضمان كامل)
const hits = new Map();
function limited(ip) {
  const now = Date.now();
  if (hits.size > 1000) hits.clear();
  const l = (hits.get(ip) || []).filter(t => now - t < 60000);
  l.push(now);
  hits.set(ip, l);
  return l.length > 10;
}
export default {
  async fetch(req, env) {
    if (req.method !== 'POST') return new Response('', { status: 405 });
    if (limited(req.headers.get('cf-connecting-ip') || '')) return new Response('', { status: 429 });
    const { q } = await req.json().catch(() => ({}));
    if (typeof q !== 'string' || !q.trim() || q.length > 300) return new Response('', { status: 400 });
    const r = await fetch('https://api.tavily.com/search', {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${env.TAVILY_KEY}` },
      body: JSON.stringify({ query: q, max_results: 5 }),
    });
    if (!r.ok) return new Response('', { status: 502 });
    const d = await r.json();
    return Response.json({ results: (d.results || []).map(x => ({ title: x.title, url: x.url, content: String(x.content || '').slice(0, 600) })) });
  },
};
