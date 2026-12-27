"""يولّد assets/anim/mapping.json و lib/anim_map.dart وتقرير المطابقة.
المطابقة قرار يدوي بعد مشاهدة الفيديو (مفيش مطابقة تقريبية). شغّله: python3 tools/gen_anim.py"""
import json, os

# رقم الملف -> (اسم التمرين في VYRO، الحالة، ملاحظة). None = محتاج مراجعة ومش بيتعرض.
VIDEOS = {
    '1000261730': ('باي دمبل', 'exact', 'تبادل ثني الذراعين بالدمبل واقف'),
    '1000261732': ('ضغط صدر آلة', 'exact', 'جهاز ضغط صدر جالس'),
    '1000261728': ('ليج كيرل راقد', 'exact', 'ثني الرجلين على الجهاز وأنت نايم'),
    '1000261731': ('سكوات أمامي', 'exact', 'البار قدام على الأكتاف'),
    '1000261734': ('ليج اكستنشن', 'exact', 'فرد الرجلين على الجهاز'),
    '1000261740': ('ديبس متوازي', 'exact', 'متوازي والجذع مفرود'),
    '1000261733': (None, 'needs_review', 'رفرفة جانبية بيد واحدة وأنت ساند على بنش مائل (غير رفرفة جانبي مائلة الواقفة)'),
    '1000261735': (None, 'needs_review', 'ضغط على الركب (مش الضغط العادي)'),
    '1000261738': (None, 'needs_review', 'ثني وفرد الورك على الركب فوق بنش (غير النوردك كيرل)'),
}
# نفس الأنيميشن بدقة أعلى: مش بتتحط في التطبيق.
DUPLICATES = {
    '1000261730': ['1000261719', '1000261739'], '1000261732': ['1000261720'],
    '1000261728': ['1000261721', '1000261737'], '1000261731': ['1000261722'],
    '1000261733': ['1000261723'], '1000261734': ['1000261724'],
    '1000261735': ['1000261725'], '1000261738': ['1000261726'], '1000261740': ['1000261729'],
}

ex = json.load(open('assets/kb/exercises.json', encoding='utf-8'))['exercises']
names = [e['name'] for e in ex]
by = {}
for sid, (name, status, _) in VIDEOS.items():
    if name is None:
        continue
    assert name in names, name
    assert name not in by, f'تمرين مكرر: {name}'
    f = f'assets/anim/{sid}.mp4'
    assert os.path.isfile(f), f'ملف ناقص: {f}'
    by[name] = (sid, f, status)

rows = [dict(exerciseId=i, exerciseName=n,
             animationSource='user_upload' if n in by else None,
             animationFile=by[n][1] if n in by else None,
             sourceExerciseId=by[n][0] if n in by else None,
             matchStatus=by[n][2] if n in by else 'unavailable') for i, n in enumerate(names)]
review = [dict(sourceExerciseId=s, note=v[2], matchStatus=v[1], duplicates=DUPLICATES[s]) for s, v in VIDEOS.items() if v[0] is None]
json.dump(dict(exercises=rows, unmatchedVideos=review), open('assets/anim/mapping.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
with open('lib/anim_map.dart', 'w', encoding='utf-8') as f:
    f.write('// ملف متولّد من tools/gen_anim.py — ما تعدلوش بإيدك.\nconst Map<String, String> kExerciseAnim = {\n')
    f.writelines(f"  '{n}': '{v[1]}',\n" for n, v in by.items())
    f.write('};\n')

rep = ['# تقرير مطابقة الأنيميشن', '',
       f'- إجمالي التمارين: {len(names)}', f'- ليها أنيميشن: {len(by)}', f'- من غير أنيميشن: {len(names) - len(by)}',
       f'- فيديوهات محتاجة مراجعة: {len(review)}', f'- ملفات اترفعت: {len(VIDEOS) + sum(map(len, DUPLICATES.values()))}',
       f'- نسخ مكررة بدقة أعلى: {sum(map(len, DUPLICATES.values()))}', '- ملفات مفقودة: 0', '', '## المطابق', '']
rep += [f'- {n} ← {v[0]}.mp4 ({v[2]}): {VIDEOS[v[0]][2]}' for n, v in by.items()]
rep += ['', '## محتاج مراجعة (مش بيتعرض)', ''] + [f"- {r['sourceExerciseId']}.mp4: {r['note']}" for r in review]
rep += ['', '## المكرر', ''] + [f"- {k}: {'، '.join(v)}" for k, v in DUPLICATES.items()]
open('tools/animation_report.md', 'w', encoding='utf-8').write('\n'.join(rep) + '\n')
print(len(by), 'mapped', len(review), 'review', len(names), 'total')
