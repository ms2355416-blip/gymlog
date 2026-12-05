"""Shared helpers for the food-image pipeline (no network code here)."""
import hashlib, json, os, re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]           # project root
LIB = ROOT / 'lib'
OUT_DIR = ROOT / 'assets' / 'foods'
IMG_DIR = OUT_DIR / 'img'
WORK = Path(__file__).resolve().parent / 'work'      # caches + state (git-ignored)
DB_PATH = OUT_DIR / 'food_images.json'               # full record per food (source of truth)
INDEX_PATH = OUT_DIR / 'index.json'                  # compact {food_id: file} read by the app
IMG_SIZE = 384
AUTO, REVIEW = 0.80, 0.55                            # confidence thresholds

# ---------------------------------------------------------------- ids
def fnv1a(s: str) -> int:
    h = 0x811c9dc5
    for b in s.encode('utf-8'):
        h ^= b
        h = (h * 0x01000193) & 0xFFFFFFFF
    return h

def food_id(name: str, cat: str) -> str:
    """Must stay identical to foodId() in lib/foodimg.dart."""
    return 'f%08x' % fnv1a(f'{name}|{cat}')

# ---------------------------------------------------------------- parsing the Dart data
def _block(path, var):
    s = (LIB / path).read_text(encoding='utf-8')
    m = re.search(r"const String " + var + r"=r'''(.*?)'''", s, re.S)
    return [l for l in m.group(1).strip().split('\n')]

def load_foods():
    rows = _block('data.dart', 'rawFood') + _block('data2.dart', 'rawFood2') + _block('data2.dart', 'rawFood3')
    foods, seen = [], {}
    for l in rows:
        a = l.split('|')
        fid = food_id(a[0], a[1])
        if fid in seen:
            raise SystemExit(f'ID collision: {a[0]} / {seen[fid]}')
        seen[fid] = a[0]
        foods.append({'food_id': fid, 'name_ar': a[0], 'cat': a[1]})
    return foods

# ---------------------------------------------------------------- Arabic -> English
def norm_ar(s):
    s = re.sub(r'[\u064B-\u0652\u0640]', '', s)
    s = re.sub('[أإآ]', 'ا', s).replace('ى', 'ي')
    return s

# tokens or phrases -> english. Phrases (2-3 words) are matched first. Edit freely.
_LEX = """
فراخ=chicken;دجاج=chicken;ديك رومي=turkey;رومي=turkey;صدر=breast;فخذ=thigh;وراك=drumsticks;جناح=wings;جلد=skin;بدون جلد=skinless;بالجلد=with skin
لحم=meat;لحمة=meat;بقري=beef;جاموسي=buffalo meat;ضاني=lamb;ضان=lamb;ضأن=lamb;عجل=veal;ستيك=steak;مفروم=minced;كفتة=kofta;كباب=kebab;كبدة=liver;برجر=burger;همبرجر=hamburger
سجق=sausage;بيكون=bacon;جامبون=ham;لانشون=luncheon meat;شاورما=shawarma;بط=duck;حمام=pigeon;سمان=quail;ارنب=rabbit;كلاوي=kidney;قلب=heart;لسان=tongue;كوارع=trotters
سمك=fish;سلمون=salmon;تونة=tuna;ماكريل=mackerel;سردين=sardines;بلطي=tilapia;قاروص=sea bass;دنيس=sea bream;هامور=grouper;موسي=sole;فيليه=fillet;جمبري=shrimp;كابوريا=crab;كاليماري=calamari;اخطبوط=octopus;محار=oysters;رنجة=herring;كافيار=caviar;القد=cod;شبوط=carp
بيض=egg;بيضه=egg;اومليت=omelette;لبن=milk;حليب=milk;زبادي=yogurt;رايب=yogurt;جبنة=cheese;جبن=cheese;شيدر=cheddar;موزاريلا=mozzarella;فيتا=feta cheese;ريكوتا=ricotta;حلوم=halloumi;قريش=cottage cheese;لبنة=labneh;زبدة=butter;سمن=ghee;قشطة=cream;كريمة=cream;مايونيز=mayonnaise
ارز=rice;رز=rice;بسمتي=basmati rice;مكرونة=pasta;سباجيتي=spaghetti;شعيرية=vermicelli;نودلز=noodles;عيش=bread;خبز=bread;توست=toast bread;فينو=bread roll;باجيت=baguette;تورتيلا=tortilla;شوفان=oats;برغل=bulgur;كسكسي=couscous;كينوا=quinoa;دقيق=flour;جرانولا=granola;فشار=popcorn;كرواسون=croissant;فطير=pie pastry
بطاطس=potato;بطاطا=sweet potato;بطاطس حلوة=sweet potato;طماطم=tomato;خيار=cucumber;جزر=carrot;بصل=onion;ثوم=garlic;فلفل=pepper;فلفل رومي=bell pepper;باذنجان=eggplant;كوسة=zucchini;سبانخ=spinach;بروكلي=broccoli;قرنبيط=cauliflower;كرنب=cabbage;خس=lettuce;جرجير=arugula;بامية=okra;ملوخية=molokhia;فاصوليا=green beans;بسلة=peas;ذرة=corn;فطر=mushrooms;لفت=turnip;شمندر=beetroot;بنجر=beetroot;خرشوف=artichoke;قرع=pumpkin;يقطين=pumpkin;كرفس=celery;فجل=radish;بقدونس=parsley;كزبرة=coriander;نعناع=mint;زنجبيل=ginger;هليون=asparagus;كراث=leek;زيتون=olives;مخلل=pickled
تفاح=apple;موز=banana;برتقال=orange;يوسفي=mandarin;فراولة=strawberry;عنب=grapes;مانجو=mango;بطيخ=watermelon;شمام=cantaloupe melon;تمر=dates;رمان=pomegranate;خوخ=peach;مشمش=apricot;جوافة=guava;اناناس=pineapple;كمثري=pear;كيوي=kiwi;تين=figs;جريب فروت=grapefruit;ليمون=lemon;افوكادو=avocado;زبيب=raisins;توت=berries;بابايا=papaya;برقوق=plum;بلح=dates;ليتشي=lychee;كرز=cherry;كريز=cherry
فول=fava beans;فول مدمس=ful medames;عدس=lentils;حمص=chickpeas;لوبيا=black eyed peas;ترمس=lupini beans;فلافل=falafel;طعمية=falafel;كشري=koshari;مسقعة=moussaka;حواوشي=hawawshi;فتة=fattah;محشي=stuffed vegetables;ورق عنب=stuffed grape leaves;ملوخية=molokhia;بيصارة=bissara;كنافة=kunafa;بسبوسة=basbousa;قطايف=qatayef;مهلبية=muhallebi;بقلاوة=baklava;ام علي=om ali;كحك=kahk;طاجن=tagine;شوربة=soup;صينية=baked dish;سلطة=salad;تبولة=tabbouleh
لوز=almonds;جوز=walnuts;كاجو=cashews;فستق=pistachios;بندق=hazelnuts;سوداني=peanuts;فول سوداني=peanuts;سمسم=sesame;طحينة=tahini;طحينية=tahini;بذور=seeds;لب=seeds;عباد الشمس=sunflower;زيت=oil;زيت زيتون=olive oil;عسل=honey;حلاوة=halva;سكر=sugar;مكسرات=nuts
شوكولاتة=chocolate;شيكولاتة=chocolate;بسكويت=biscuit;ويفر=wafer;شيبسي=potato chips;شيبس=potato chips;كيك=cake;كيكة=cake;مافن=muffin;كريب=crepe;دونات=doughnut;بانكيك=pancake;ايس كريم=ice cream;آيس كريم=ice cream;بيتزا=pizza;ساندوتش=sandwich;ناجتس=chicken nuggets;هوت دوج=hot dog;بوري=puree;مربي=jam;كاتشب=ketchup;صلصة=sauce;صوص=sauce
عصير=juice;مشروب=drink;شاي=tea;قهوة=coffee;كولا=cola;بيبسي=pepsi;سبرايت=sprite;ميرندا=fanta;ماء=water;سموذي=smoothie;شيك=shake;مشروب طاقة=energy drink;ريد بول=energy drink
بروتين=protein;بودرة=powder;واي=whey;بار=bar;فانيليا=vanilla;كرياتين=creatine
نيئ=raw;نيئة=raw;نيء=raw;طازج=fresh;طازجة=fresh;مطبوخ=cooked;مطبوخة=cooked;مشوي=grilled;مشوية=grilled;مقلي=fried;مقلية=fried;مسلوق=boiled;مسلوقة=boiled;معلب=canned;معلبة=canned;علبة=canned;مجمد=frozen;مجمدة=frozen;مجفف=dried;مجففة=dried;مدخن=smoked;مدخنة=smoked;بالفرن=baked;محمص=roasted;مهروسة=mashed;كامل=whole;كاملة=whole
اخضر=green;خضراء=green;احمر=red;حمراء=red;اسود=black;ابيض=white;بيضاء=white;اصفر=yellow;ازرق=blue;بني=brown;ذهبي=golden
قليل الدسم=low fat;قليلة الدسم=low fat;خالي الدسم=fat free;خالية الدسم=fat free;كامل الدسم=full fat;بدون سكر=sugar free;بدون=without;الدسم=fat;بالحليب=with milk;بالزبدة=with butter;بالخضار=with vegetables;بالارز=with rice;بالمكسرات=with nuts;بالطماطم=with tomato;بالفراخ=with chicken;باللبن=with milk;بالسكر=with sugar;بالقشطة=with cream;بالطحينة=with tahini;باللحم=with meat;بالخبز=with bread;بالخل=with vinegar;بالفستق=with pistachio;بالخيار=with cucumber;بالجزر=with carrot;بالشعرية=with vermicelli;بلدي=baladi;فواكه=fruit;فاكهة=fruit;مشكل=mixed;مشكلة=mixed;قمح=wheat;مثلثات=triangle cheese;تشيز=cheese;هند=india;الهند=india;جوز الهند=coconut;يوناني=greek;داكنة=dark;غنوج=ghanoush;بابا=baba;حلوة=sweet;سادة=plain;دايت=diet;جاف=dried;مملح=salted;جاهز=ready made;مغلف=packaged;ماعز=goat;شعير=barley;الصويا=soy;صويا=soy;كريمي=creamy;كريم=cream;طاقة=energy;سريعة=instant;بازلاء=peas;سميد=semolina;نشا=starch;شبت=dill;حار=hot;دم=blood;ساق=drumstick;قوانص=gizzards;ثعبان=eel;شمسي=sun dried;روماني=romaine lettuce;عسلي=honey;سوري=syrian;شامي=syrian bread;فروت=fruit;كورن فليكس=corn flakes;فليكس=flakes;بشاميل=bechamel;مجدول=medjool dates;توت العليق=raspberry;العليق=raspberry;نكتارين=nectarine;باشن فروت=passion fruit;باشن=passion;التنين=dragon;سلق=chard;فريك=freekeh;الحبوب=grains;بيبي=baby;زيرو=zero;ريو=rio;ريب=rib;اي=eye;عين جمل=walnut
بالزيت=in oil;بالماء=in water;بالصلصة=in tomato sauce;بالشوكولاتة=chocolate;بالليمون=with lemon;بالثوم=with garlic;بالجبنة=cheese;بالعسل=honey
"""
LEX = {}
for chunk in _LEX.strip().replace('\n', ';').split(';'):
    if '=' in chunk:
        k, v = chunk.split('=', 1)
        LEX[norm_ar(k.strip())] = v.strip()

STOP = {'with', 'and', 'of', 'the', 'in', 'a', 'an', 'for', 'on'}
STATE_GROUPS = {
    'raw': {'raw', 'uncooked'},
    'grilled': {'grilled', 'roasted', 'barbecue', 'bbq', 'baked'},
    'fried': {'fried', 'frying'},
    'boiled': {'boiled', 'steamed'},
    'canned': {'canned', 'tinned'},
    'frozen': {'frozen'},
    'dried': {'dried', 'dehydrated'},
    'cooked': {'cooked'},
}
WORD2STATE = {w: g for g, ws in STATE_GROUPS.items() for w in ws}
COOKED_FAMILY = {'cooked', 'grilled', 'fried', 'boiled'}

def translate(name_ar: str):
    """-> (name_en, states, untranslated_arabic_tokens). Longest phrase first."""
    s = norm_ar(re.sub(r'[()،,/\-]', ' ', name_ar))
    toks = s.split()
    out, unk, i = [], [], 0
    while i < len(toks):
        for n in (3, 2, 1):
            ph = ' '.join(toks[i:i + n])
            if len(toks[i:i + n]) == n and ph in LEX:
                out.append(LEX[ph]); i += n; break
        else:
            t = toks[i]
            # try dropping a leading و / ال / ب
            alt = [re.sub(r'^(وال|ال|و|ب|ل)', '', t)]
            hit = next((LEX[a] for a in alt if a in LEX), None)
            if hit:
                out.append(hit)
            elif re.search(r'[\u0600-\u06FF]', t):
                unk.append(t)
            else:
                out.append(t)
            i += 1
    en = ' '.join(out)
    words = [w for w in re.findall(r"[a-z0-9']+", en.lower())]
    states = {WORD2STATE[w] for w in words if w in WORD2STATE}
    return en, states, unk

# ---------------------------------------------------------------- scoring
BAD_TITLE = re.compile(r'\b(logo|map|diagram|drawing|illustration|painting|icon|chart|poster|stamp|flag|menu|cover|screenshot|svg|sculpture|statue|mural)\b', re.I)
COLLAGE = re.compile(r'\b(variety|assorted|market|stall|vendor|shop|store|supermarket|shelf|shelves|aisle)\b', re.I)

def stem(w):
    w = w.lower()
    for suf in ('ies', 'es', 's'):
        if w.endswith(suf) and len(w) > len(suf) + 2:
            return w[:-len(suf)] + ('y' if suf == 'ies' else '')
    return w

def toks(text):
    return [stem(w) for w in re.findall(r"[a-z0-9\u0600-\u06FF]+", norm_ar(text.lower())) if w not in STOP and len(w) > 1]

def score(query_en, states, unk, title, desc=''):
    """Return match confidence 0..1 for one candidate. Deterministic, no network."""
    if BAD_TITLE.search(title):
        return 0.0
    q = toks(query_en) + [stem(u) for u in unk]
    if not q:
        return 0.0
    t_set, d_set = set(toks(title)), set(toks(desc))
    cov = sum(1.0 if w in t_set else 0.6 if w in d_set else 0.0 for w in q) / len(q)
    conf = cov * 0.9
    if t_set and q:  # precision: title full of unrelated words is less certain
        extra = len(t_set - set(q)) - 1
        conf -= min(0.15, max(0, extra) * 0.03)
    tw_states = {WORD2STATE[w] for w in re.findall(r'[a-z]+', title.lower()) if w in WORD2STATE}
    if states:
        for st in tw_states:
            ok = st in states or (st in COOKED_FAMILY and states & COOKED_FAMILY and 'cooked' in (states | {st}))
            if not ok:
                conf -= 0.4
        if states & tw_states:
            conf += 0.1
    elif tw_states:
        conf -= 0.1
    if unk:
        conf = min(conf, 0.7)          # we could not fully translate the name -> never auto-accept
    if COLLAGE.search(title):
        conf -= 0.2
    return max(0.0, min(1.0, conf))

def status_for(conf):
    return 'matched' if conf >= AUTO else 'review' if conf >= REVIEW else 'missing'

# ---------------------------------------------------------------- licenses
OK_LICENSE = re.compile(r'^(cc0|public domain|pd\b|pdm|cc[ -]by(?![ -](nc|nd))(?:[ -]sa)?\b)', re.I)

def license_ok(name: str) -> bool:
    n = (name or '').strip().lower()
    if re.search(r'\b(nc|nd)\b|non-?commercial|no derivs|fair use|all rights', n):
        return False
    return bool(OK_LICENSE.match(n))

# ---------------------------------------------------------------- image processing
def process_image(raw: bytes, dest: Path):
    """Center-crop to 1:1, resize, save WebP. Returns (ok, reason, sha256_of_source)."""
    from PIL import Image, ImageStat
    import io
    sha = hashlib.sha256(raw).hexdigest()
    try:
        im = Image.open(io.BytesIO(raw)); im.load()
    except Exception as e:
        return False, f'unreadable:{e}', sha
    if min(im.size) < 300:
        return False, f'too-small:{im.size}', sha
    if im.mode in ('RGBA', 'LA', 'P'):
        im = im.convert('RGBA'); bg = Image.new('RGB', im.size, (255, 255, 255)); bg.paste(im, mask=im.split()[-1]); im = bg
    else:
        im = im.convert('RGB')
    w, h = im.size; s = min(w, h)
    im = im.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s)).resize((IMG_SIZE, IMG_SIZE), Image.LANCZOS)
    if max(ImageStat.Stat(im).stddev) < 6:
        return False, 'blank-image', sha
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix('.tmp')
    im.save(tmp, 'WEBP', quality=72, method=6)
    os.replace(tmp, dest)
    return True, 'ok', sha

def verify_file(path: Path):
    """Re-open the saved file: the only thing that makes a link count as verified."""
    from PIL import Image
    try:
        with Image.open(path) as im:
            im.load()
            return im.format == 'WEBP' and im.size == (IMG_SIZE, IMG_SIZE) and path.stat().st_size > 1500
    except Exception:
        return False

def load_db():
    return json.loads(DB_PATH.read_text(encoding='utf-8')) if DB_PATH.exists() else {}

def save_json(path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(obj, ensure_ascii=False, indent=1), encoding='utf-8')
    os.replace(tmp, path)
