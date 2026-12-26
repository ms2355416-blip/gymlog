// Cloudflare Worker: المفتاح في secret اسمه TAVILY_KEY
export default {
  async fetch(req, env) {
    if (req.method !== 'POST') return new Response('', { status: 405 });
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
