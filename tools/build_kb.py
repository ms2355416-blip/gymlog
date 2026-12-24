"""يولّد assets/kb/*.json من بيانات التطبيق. شغّله بعد أي تعديل في data*.dart أو glossary.dart.
اختبار test/kb_test.dart يفشل لو الملفات مش مطابقة."""
import ast, json, re
src = {n: open(f'lib/{n}.dart', encoding='utf-8').read() for n in ('data', 'data2', 'glossary')}
allsrc = '\n'.join(src.values())

def raw(name):
    return re.search(rf"const String {name}=r'''(.*?)'''", allsrc, re.S).group(1).strip().split('\n')

def listlit(name, s):
    start = s.index('[', re.search(rf'\b{name}\s*=', s).end())
    depth, i, q = 0, start, None
    while True:
        c = s[i]
        if q:
            if c == '\\': i += 1
            elif c == q: q = None
        elif c in '\'"': q = c
        elif s.startswith('//', i): i = s.index('\n', i)
        elif c == '[': depth += 1
        elif c == ']':
            depth -= 1
            if not depth: break
        i += 1
    return ast.literal_eval(s[start:i + 1])

en = listlit('enEx', src['data'])
ex = []
def add(n, english, eq, pt, pri, sec, lv):
    ex.append(dict(name=n, en=english, equipment=eq, pattern=pt, primary=pri, secondary=sec.split(',') if sec else [], level=int(lv)))
for i, l in enumerate(raw('rawEx')):
    p = l.split('|'); add(p[0], en[i] if i < len(en) else p[0], *p[1:6])
for l in raw('rawEx2') + raw('rawEx3'):
    p = l.split('|'); add(p[1], p[0], *p[2:7])

pat = {}
S = r"'(?:\\.|[^'\\])*'"
for m in re.finditer(rf"'(\w+)':Pat\(({S}),(?:true|false),\[\[.*?\]\],(\[(?:{S},?)*\]),(\[(?:{S},?)*\])\)", src['data']):
    pat[m.group(1)] = dict(title=ast.literal_eval(m.group(2)), steps=ast.literal_eval(m.group(3)), mistakes=ast.literal_eval(m.group(4)))

foods = []
for l in raw('rawFood') + raw('rawFood2') + raw('rawFood3'):
    a = l.split('|')
    foods.append(dict(name=a[0], category=a[1], per_100g=dict(kcal=float(a[2]), protein=float(a[3]), carbs=float(a[4]), fat=float(a[5]), fiber=float(a[6]))))

pairs = lambda rows: [dict(title=t, text=x) for t, x in rows]
info = pairs(listlit('learnData', src['data']) + listlit('learnMore', src['data2']))
terms = pairs(listlit('glossary', src['glossary']))
for name, obj in [('exercises', dict(patterns=pat, exercises=ex)), ('foods', foods), ('info', info), ('terms', terms)]:
    with open(f'assets/kb/{name}.json', 'w', encoding='utf-8') as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)
print(len(ex), 'exercises', len(pat), 'patterns', len(foods), 'foods', len(info), 'info', len(terms), 'terms')
missing = {e['pattern'] for e in ex} - set(pat)
print('patterns without text:', missing)
