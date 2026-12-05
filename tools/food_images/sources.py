"""Source clients. All responses are cached on disk so reruns cost nothing.

Licensing notes (checked per file, not per source):
 - Wikimedia Commons: every file has its own license. Only CC0 / Public domain / CC BY / CC BY-SA are accepted;
   NC / ND / fair-use are rejected. Author + license are stored for attribution.
 - Open Food Facts: product photos are published under CC BY-SA (data under ODbL). Accepted with attribution.
 - USDA FoodData Central: public domain data, but it has NO food photos -> not used for images.
"""
import hashlib, json, re, time, urllib.parse, urllib.request, html
from foodlib import WORK, license_ok

UA = 'GymLogFoodImages/1.0 (personal fitness app; contact: set-your-email@example.com)'
_last = {}
MIN_GAP = {'commons.wikimedia.org': 0.4, 'world.openfoodfacts.org': 6.5, 'upload.wikimedia.org': 0.4, 'images.openfoodfacts.org': 0.3}

def _throttle(url):
    host = urllib.parse.urlparse(url).netloc
    gap = MIN_GAP.get(host, 0.3)
    wait = _last.get(host, 0) + gap - time.time()
    if wait > 0:
        time.sleep(wait)
    _last[host] = time.time()

def http_get(url, binary=False, retries=3):
    for i in range(retries):
        _throttle(url)
        try:
            req = urllib.request.Request(url, headers={'User-Agent': UA})
            with urllib.request.urlopen(req, timeout=30) as r:
                data = r.read()
            return data if binary else data.decode('utf-8')
        except Exception as e:
            if i == retries - 1:
                raise
            time.sleep(2 * (i + 1))

def cached_json(url):
    p = WORK / 'search' / (hashlib.sha1(url.encode()).hexdigest() + '.json')
    if p.exists():
        return json.loads(p.read_text(encoding='utf-8'))
    d = json.loads(http_get(url))
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(d, ensure_ascii=False), encoding='utf-8')
    return d

def cached_image(url):
    p = WORK / 'img' / (hashlib.sha1(url.encode()).hexdigest() + '.bin')
    if p.exists():
        return p.read_bytes()          # never download the same URL twice
    b = http_get(url, binary=True)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_bytes(b)
    return b

def _strip(s):
    return html.unescape(re.sub(r'<[^>]+>', '', s or '')).strip()

# ------------------------------------------------------------------ Wikimedia Commons
def commons_search(q, limit=8):
    """Yield candidate dicts {title, desc, url, page, license, author, source}."""
    params = {
        'action': 'query', 'format': 'json', 'generator': 'search', 'gsrnamespace': 6,
        'gsrsearch': f'{q} filetype:bitmap', 'gsrlimit': limit, 'prop': 'imageinfo',
        'iiprop': 'url|extmetadata|size|mime', 'iiurlwidth': 800,
    }
    d = cached_json('https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(params))
    for pg in (d.get('query', {}).get('pages', {}) or {}).values():
        ii = (pg.get('imageinfo') or [{}])[0]
        md = ii.get('extmetadata', {})
        lic = _strip(md.get('LicenseShortName', {}).get('value'))
        if not license_ok(lic) or ii.get('mime') not in ('image/jpeg', 'image/png', 'image/webp'):
            continue
        yield {
            'title': re.sub(r'\.\w+$', '', pg['title'].replace('File:', '')).replace('_', ' '),
            'desc': _strip(md.get('ImageDescription', {}).get('value'))[:300],
            'url': ii.get('thumburl') or ii.get('url'),
            'page': ii.get('descriptionurl'),
            'license': lic,
            'author': _strip(md.get('Artist', {}).get('value'))[:120],
            'source': 'wikimedia_commons',
        }

# ------------------------------------------------------------------ Open Food Facts
def off_search(q, limit=10):
    params = {'search_terms': q, 'search_simple': 1, 'action': 'process', 'json': 1, 'page_size': limit,
              'fields': 'code,product_name,brands,image_front_url'}
    d = cached_json('https://world.openfoodfacts.org/cgi/search.pl?' + urllib.parse.urlencode(params))
    for p in d.get('products', []):
        if not p.get('image_front_url') or not p.get('product_name'):
            continue
        yield {
            'title': p['product_name'], 'desc': '', 'brand': (p.get('brands') or '').lower(),
            'url': p['image_front_url'],
            'page': f"https://world.openfoodfacts.org/product/{p['code']}",
            'license': 'CC BY-SA', 'author': 'Open Food Facts contributors', 'source': 'open_food_facts',
        }
