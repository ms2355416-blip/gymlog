#!/usr/bin/env python3
"""Food image pipeline. Resumable: finished foods are skipped on re-run.

  python3 run.py --pilot                # 20 stratified items (start here)
  python3 run.py --pilot --dry-run      # only show candidates + confidence, download nothing
  python3 run.py --all                  # everything not yet processed
  python3 run.py --all --retry-missing  # re-try items that had no match
  python3 run.py --ids f1a2b3c4,...     # specific items
  python3 run.py --approve f1a2b3c4     # accept a reviewed image   (--reject to drop it)
  python3 run.py --report               # rebuild index.json, review.html, report.md only
"""
import argparse, json, sys
from foodlib import *
import sources as S

PACKAGED = {'منتجات', 'مشروبات', 'مكملات'}           # these try Open Food Facts first
PILOT_FIXED = ['صدر فراخ (نيئ)', 'صدر فراخ (مطبوخ)', 'تونة معلبة بالماء', 'شيبسي', 'سمك مشوي (بلطي)']

def pick_pilot(foods, n=20):
    by_name = {f['name_ar']: f for f in foods}
    out = [by_name[x] for x in PILOT_FIXED if x in by_name]
    cats = sorted({f['cat'] for f in foods})
    i = 0
    while len(out) < n:
        cat = cats[i % len(cats)]
        pool = sorted((f for f in foods if f['cat'] == cat and f not in out), key=lambda f: fnv1a(f['food_id'] + 'pilot'))
        if pool:
            out.append(pool[0])
        i += 1
        if i > 200:
            break
    return out[:n]

def load_overrides():
    p = Path(__file__).with_name('overrides.json')
    return json.loads(p.read_text(encoding='utf-8')) if p.exists() else {}

def find_candidates(food, en, states, unk):
    cat = food['cat']
    queries = [en] if en else []
    if unk or not en:
        queries.append(food['name_ar'])
    order = ['off', 'commons'] if cat in PACKAGED else ['commons']
    cands = []
    for src in order:
        for q in queries:
            try:
                it = S.off_search(q) if src == 'off' else S.commons_search(q + (' food' if src == 'commons' and cat != 'منتجات' else ''))
                for c in it:
                    c['conf'] = score(en or food['name_ar'], states, unk, c['title'], c['desc'])
                    # a specific brand's packshot must not stand in for a different product
                    if c['source'] == 'open_food_facts' and c.get('brand') and c['brand'].split(',')[0].strip() not in food['name_ar'].lower() \
                            and c['brand'].split(',')[0].strip() not in (en or '').lower():
                        c['conf'] = min(c['conf'], 0.7)
                        c['note'] = 'brand-specific product'
                    cands.append(c)
            except Exception as e:
                print(f'   ! {src} failed for "{q}": {e}', file=sys.stderr)
        if any(c['conf'] >= AUTO for c in cands):
            break
    cands.sort(key=lambda c: -c['conf'])
    return cands

def process_food(food, db, used_hashes, ov, dry):
    fid = food['food_id']
    o = ov.get(fid) or ov.get(food['name_ar']) or {}
    en, states, unk = translate(food['name_ar'])
    if o.get('name_en'):
        en, unk = o['name_en'], []
    rec = {'food_id': fid, 'name_ar': food['name_ar'], 'name_en': en if not unk else (en or None),
           'category': food['cat'], 'image_path': None, 'image_url': None, 'source': None, 'license': None,
           'author': None, 'source_page': None, 'match_confidence': 0.0, 'status': 'missing', 'note': ''}
    if o.get('image_url'):
        cands = [{'title': en, 'desc': '', 'url': o['image_url'], 'page': o.get('page'), 'license': o.get('license', 'manual'),
                  'author': o.get('author', ''), 'source': o.get('source', 'manual'), 'conf': 0.95}]
    else:
        cands = find_candidates(food, o.get('query') or en, states, unk)
    if dry:
        print(f"{fid} {food['name_ar']!r} -> {en!r} unk={unk}")
        for c in cands[:3]:
            print(f"      {c['conf']:.2f} [{c['source']}] {c['title'][:70]}  ({c['license']})")
        return None
    for c in cands[:3]:
        if c['conf'] < REVIEW:
            break
        try:
            raw = S.cached_image(c['url'])
        except Exception as e:
            rec['note'] = f'download-failed:{e}'; continue
        dest = IMG_DIR / f'{fid}.webp'
        ok, why, sha = process_image(raw, dest)
        if not ok:
            rec['note'] = why; continue
        if not verify_file(dest):
            dest.unlink(missing_ok=True); rec['note'] = 'verify-failed'; continue
        status = status_for(c['conf'])
        if sha in used_hashes and used_hashes[sha] != fid:
            status, rec['note'] = 'review', f'same source image as {used_hashes[sha]}'
        else:
            used_hashes[sha] = fid
            rec['note'] = c.get('note', '')
        rec.update(image_path=f'img/{fid}.webp', image_url=c['url'], source=c['source'], license=c['license'],
                   author=c['author'], source_page=c['page'], match_confidence=round(c['conf'], 3), status=status,
                   src_sha=sha, matched_title=c['title'])
        return rec
    rec['note'] = rec['note'] or ('no-candidate' if not cands else 'below-threshold')
    if cands:
        rec['best_rejected'] = {'title': cands[0]['title'], 'conf': round(cands[0]['conf'], 3), 'page': cands[0].get('page')}
    return rec

# ------------------------------------------------------------------ outputs
def write_outputs(foods, db):
    ok = {k: v for k, v in db.items() if v['status'] in ('matched', 'approved') and verify_file(IMG_DIR / f'{k}.webp')}
    save_json(INDEX_PATH, {k: f'{k}.webp' for k in sorted(ok)})
    save_json(OUT_DIR / 'missing_images.json', [
        {'food_id': f['food_id'], 'name_ar': f['name_ar'], 'category': f['cat'], 'reason': db.get(f['food_id'], {}).get('note', 'not-processed')}
        for f in foods if db.get(f['food_id'], {}).get('status') in ('missing', 'rejected')])
    rows = [v for v in db.values() if v['status'] == 'review']
    h = ['<meta charset=utf-8><meta name=viewport content="width=device-width"><body dir=rtl style="font-family:sans-serif"><h2>مراجعة الصور (%d)</h2>'
         '<p>للقبول: <code>python3 run.py --approve ID</code> — للرفض: <code>--reject ID</code></p>' % len(rows)]
    for v in sorted(rows, key=lambda v: -v['match_confidence']):
        h.append(f"<div style='display:inline-block;width:210px;margin:6px;vertical-align:top;border:1px solid #ccc;padding:6px'>"
                 f"<img src='img/{v['food_id']}.webp' width=200><br><b>{v['name_ar']}</b><br><small>{v['name_en'] or ''}<br>"
                 f"مطابق: {v.get('matched_title','')[:60]}<br>ثقة {v['match_confidence']} • {v['source']}<br>{v['food_id']}<br>{v['note']}</small></div>")
    (OUT_DIR / 'review.html').write_text(''.join(h), encoding='utf-8')
    credits = ['# Image credits', '', 'Images are cropped/resized. Licenses: CC0 / Public domain / CC BY / CC BY-SA.', '']
    for k in sorted(ok):
        v = ok[k]
        credits.append(f"- {v['name_ar']} — {v['author'] or 'unknown'} — {v['license']} — {v['source_page']}")
    (OUT_DIR / 'CREDITS.md').write_text('\n'.join(credits), encoding='utf-8')
    sizes = [p.stat().st_size for p in IMG_DIR.glob('*.webp')]
    st = {s: sum(1 for v in db.values() if v['status'] == s) for s in ('matched', 'approved', 'review', 'missing', 'rejected')}
    miss_not_run = len(foods) - len(db)
    rep = f"""# تقرير صور الأطعمة
- إجمالي العناصر الغذائية: **{len(foods)}**
- تمت معالجتها حتى الآن: {len(db)} (لم تُعالَج بعد: {miss_not_run})
- مربوطة بنجاح (تحقق آلي + ثقة ≥ {AUTO}): **{st['matched']}** + معتمدة يدويًا: **{st['approved']}**
- صور تم تنزيلها ومعالجتها (ملفات WebP): **{len(sizes)}**
- تحتاج مراجعة يدوية: **{st['review']}** (افتح assets/foods/review.html)
- لم يُعثر لها على صورة: **{st['missing'] + st['rejected']}** (assets/foods/missing_images.json — تعرض أيقونة الفئة)
- إجمالي حجم الصور بعد الضغط: **{sum(sizes)/1024/1024:.2f} MB** (متوسط {(sum(sizes)/len(sizes)/1024 if sizes else 0):.1f} KB)
- الصور المعروضة في التطبيق = matched + approved فقط.
"""
    (OUT_DIR / 'report.md').write_text(rep, encoding='utf-8')
    print(rep)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--pilot', action='store_true'); ap.add_argument('--all', action='store_true')
    ap.add_argument('--ids'); ap.add_argument('--limit', type=int); ap.add_argument('--offset', type=int, default=0)
    ap.add_argument('--dry-run', action='store_true'); ap.add_argument('--retry-missing', action='store_true')
    ap.add_argument('--approve'); ap.add_argument('--reject'); ap.add_argument('--report', action='store_true')
    a = ap.parse_args()
    foods = load_foods(); db = load_db()
    if a.approve or a.reject:
        for fid in (a.approve or '').split(','):
            if fid in db: db[fid]['status'] = 'approved'
        for fid in (a.reject or '').split(','):
            if fid in db: db[fid]['status'] = 'rejected'; (IMG_DIR / f'{fid}.webp').unlink(missing_ok=True)
        save_json(DB_PATH, db); write_outputs(foods, db); return
    if a.report:
        write_outputs(foods, db); return
    if a.ids: todo = [f for f in foods if f['food_id'] in a.ids.split(',')]
    elif a.pilot: todo = pick_pilot(foods)
    elif a.all: todo = foods[a.offset:]
    else: ap.error('choose --pilot, --all, --ids, --approve/--reject or --report')
    redo = {'missing'} if a.retry_missing else set()
    todo = [f for f in todo if f['food_id'] not in db or db[f['food_id']]['status'] in redo or a.ids]
    if a.limit: todo = todo[:a.limit]
    used = {v['src_sha']: k for k, v in db.items() if v.get('src_sha')}
    ov = load_overrides()
    print(f'processing {len(todo)} items (already done: {len(db)})')
    for n, f in enumerate(todo, 1):
        rec = process_food(f, db, used, ov, a.dry_run)
        if rec is None: continue
        db[f['food_id']] = rec
        print(f"[{n}/{len(todo)}] {rec['status']:8} {rec['match_confidence']:.2f} {f['name_ar']} -> {rec.get('matched_title') or rec['note']}")
        if n % 10 == 0: save_json(DB_PATH, db)       # checkpoint: safe to Ctrl-C
    if not a.dry_run:
        save_json(DB_PATH, db); write_outputs(foods, db)

if __name__ == '__main__':
    main()
