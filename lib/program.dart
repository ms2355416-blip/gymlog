import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'foodsearch.dart' show normAr, toNum;
import 'history2.dart';
import 'live.dart';
import 'store.dart';
import 'ui.dart';
import 'work.dart' show showEx;

// ───────────────────────── نموذج البيانات (JSON بسيط) ─────────────────────────
// برنامج: {id,name,mode:'flex'|'fixed',next,days:[يوم]}
// يوم:    {id,name,dow(1..7 أو null),ex:[تمرين]}
// تمرين:  {id,n,sets,reps,rest,note,ss}   ← الاسم فقط، والعضلات بتتجاب من مكتبة التمارين
// لا يتم تخزين اسم العضلة لكل نسخة من التمرين.

int _uc = 0;
int uid() => DateTime.now().millisecondsSinceEpoch * 1000 + (_uc++ % 1000);

List get programs => store.db['programs'] as List;
List get sessions => store.db['sessions'] as List;

Map newPex(String n, {int sets = 3, String reps = '8-12', int rest = 90}) => {'id': uid(), 'n': n, 'sets': sets, 'reps': reps, 'rest': rest, 'note': '', 'ss': false};

Map newDay(String name) => {'id': uid(), 'name': name, 'dow': null, 'ex': []};

Map newProgram(String name) => {'id': uid(), 'name': name, 'mode': 'flex', 'next': 0, 'created': today(), 'days': []};

Map? programById(dynamic id) {
  for (final p in programs) {
    if (p['id'] == id) return p as Map;
  }
  return null;
}

// عضلات اليوم بتتستخرج من بيانات التمرين نفسه
List<String> dayMuscles(Map day) {
  final cnt = <String, int>{};
  for (final p in day['ex'] as List) {
    final e = BY['${p['n']}'];
    if (e == null) continue;
    cnt[e.pri] = (cnt[e.pri] ?? 0) + 2;
    for (final s in e.sec) {
      cnt[s] = (cnt[s] ?? 0) + 1;
    }
  }
  final k = cnt.keys.toList()..sort((a, b) => cnt[b]!.compareTo(cnt[a]!));
  return [for (final m in k.take(5)) gName[m] ?? m];
}

String? lastDone(Map prog, Map day) {
  String? best;
  for (final s in sessions) {
    if (s['did'] == day['id'] && (best == null || '${s['date']}'.compareTo(best) > 0)) best = '${s['date']}';
  }
  return best;
}

String agoText(String date) {
  final d = DateTime.parse(date);
  final n = DateTime.now();
  final diff = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return diff <= 0 ? 'النهاردة' : diff == 1 ? 'امبارح' : 'من $diff يوم';
}

// ───────────────────────── ترحيل الجداول القديمة (بدون حذف أي شيء) ─────────────────────────
void migrateRoutines() {
  if (store.db['progMig'] == true) return;
  try {
    for (final r in store.db['routines'] as List) {
      if (r is! Map || r['d'] is! List) continue;
      final p = newProgram('${r['n']} (قديم)');
      for (final d in r['d'] as List) {
        if (d is! List || d.length < 2) continue;
        final rows = d.length > 3 && d[3] is List ? d[3] as List : const [];
        final day = newDay('${d[0]}');
        for (final n in d[1] as List) {
          Map? row;
          for (final x in rows) {
            if (x is Map && x['ex'] == n) {
              row = x;
              break;
            }
          }
          final reps = row != null && '${row['reps']}'.trim().isNotEmpty ? '${row['reps']}'.trim() : '8-12';
          (day['ex'] as List).add(newPex('$n', reps: reps));
        }
        (p['days'] as List).add(day);
      }
      if ((p['days'] as List).isNotEmpty) programs.add(p);
    }
    store.db['progMig'] = true;
    store.touch();
  } catch (_) {}
}

// ───────────────────────── قوالب جاهزة ─────────────────────────
const _tpl = <String, List<List<dynamic>>>{
  'PPL': [
    ['Push', ['بنش برس بار', 'بنش مائل دمبل', 'ضغط أكتاف دمبل', 'رفرفة جانبي دمبل', 'ترايسبس بوش داون']],
    ['Pull', ['سحب علوي', 'تجديف كابل جالس', 'تجديف دمبل', 'رفرفة خلفية', 'باي دمبل']],
    ['Legs', ['سكوات بار', 'ليج برس', 'رومانيان ديدلفت', 'ليج كيرل جالس', 'رفع سمانة واقف']],
  ],
  'Upper / Lower': [
    ['Upper A', ['بنش برس بار', 'سحب علوي', 'ضغط أكتاف دمبل', 'تجديف كابل جالس', 'باي دمبل', 'ترايسبس بوش داون']],
    ['Lower A', ['سكوات بار', 'رومانيان ديدلفت', 'ليج برس', 'ليج كيرل جالس', 'رفع سمانة واقف']],
    ['Upper B', ['بنش مائل دمبل', 'تجديف دمبل', 'أرنولد برس', 'عقلة', 'رفرفة جانبي دمبل', 'فرنش برس']],
    ['Lower B', ['هاك سكوات', 'هيب ثراست', 'ليج كيرل راقد', 'ليج اكستنشن', 'رفع سمانة جالس']],
  ],
  'Full Body': [
    ['Full A', ['سكوات بار', 'بنش برس بار', 'تجديف دمبل', 'ضغط أكتاف دمبل', 'بلانك']],
    ['Full B', ['رومانيان ديدلفت', 'بنش مائل دمبل', 'سحب علوي', 'لانجز دمبل', 'كرانش كابل']],
    ['Full C', ['ليج برس', 'ضغط صدر آلة', 'تجديف آلة', 'رفرفة جانبي دمبل', 'رفع أرجل']],
  ],
  'Bro Split': [
    ['صدر', ['بنش برس بار', 'بنش مائل دمبل', 'فلاي دمبل', 'تجميع كابل']],
    ['ظهر', ['سحب علوي', 'تجديف بار', 'تجديف كابل جالس', 'سحب بذراع مستقيمة']],
    ['أكتاف', ['ضغط أكتاف دمبل', 'رفرفة جانبي دمبل', 'رفرفة خلفية', 'رفرفة أمامي']],
    ['دراعات', ['باي بار', 'باي دمبل', 'هامر كيرل', 'بوش داون بالحبل', 'فرنش برس']],
    ['رجلين', ['سكوات بار', 'ليج برس', 'ليج اكستنشن', 'ليج كيرل جالس', 'رفع سمانة واقف']],
  ],
};

Map programFromTemplate(String name, String key) {
  final p = newProgram(name);
  final t = _tpl[key];
  if (t == null) {
    (p['days'] as List).add(newDay('يوم 1'));
    return p;
  }
  for (final d in t) {
    final day = newDay('${d[0]}');
    for (final n in d[1] as List<String>) {
      if (BY.containsKey(n)) (day['ex'] as List).add(newPex(n));
    }
    (p['days'] as List).add(day);
  }
  return p;
}

Map _copyDay(Map d) {
  final c = Map<String, dynamic>.from(d);
  c['id'] = uid();
  c['name'] = '${d['name']} (نسخة)';
  c['ex'] = [
    for (final e in d['ex'] as List) {...Map<String, dynamic>.from(e as Map), 'id': uid()}
  ];
  return c;
}

Map _copyProgram(Map p) {
  final c = Map<String, dynamic>.from(p);
  c['id'] = uid();
  c['name'] = '${p['name']} (نسخة)';
  c['created'] = today();
  c['next'] = 0;
  c['days'] = [
    for (final d in p['days'] as List) {...Map<String, dynamic>.from(d as Map), 'id': uid(), 'ex': [for (final e in d['ex'] as List) {...Map<String, dynamic>.from(e as Map), 'id': uid()}]}
  ];
  return c;
}

// ───────────────────────── اختيار تمرين من المكتبة (بحث ثم ضغطة) ─────────────────────────
Future<Ex?> pickExercise(BuildContext c, {String? muscle}) {
  return showModalBottomSheet<Ex>(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => _Picker(muscle: muscle));
}

class _Picker extends StatefulWidget {
  final String? muscle;
  const _Picker({this.muscle});
  @override
  State<_Picker> createState() => _PS();
}

class _PS extends State<_Picker> {
  final q = TextEditingController();
  String? mu;
  static const ms = ['chest', 'back', 'shoulders', 'biceps', 'triceps', 'abs', 'quads', 'hams', 'glutes', 'calves', 'forearms'];

  @override
  void initState() {
    super.initState();
    mu = widget.muscle;
  }

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final f = normAr(q.text);
    var l = EXS.where((e) => (mu == null || e.pri == mu) && (f.isEmpty || normAr(e.n).contains(f) || normAr(e.en).contains(f))).toList();
    final total = l.length;
    l = l.take(60).toList();
    return SafeArea(
        child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
            child: SizedBox(
                height: MediaQuery.of(c).size.height * .8,
                child: Column(children: [
                  Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 6), child: field(c, q, 'ابحث عن تمرين… (عربي أو English)', on: (_) => setState(() {}))),
                  SizedBox(
                      height: 40,
                      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                        Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, 'الكل', mu == null, () => setState(() => mu = null))),
                        for (final m in ms) Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, gName[m] ?? m, mu == m, () => setState(() => mu = m)))
                      ])),
                  Expanded(
                      child: ListView.builder(
                          padding: const EdgeInsets.all(10),
                          itemCount: l.length + (total > l.length ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i >= l.length) return Padding(padding: const EdgeInsets.all(12), child: Text('وفيه ${total - l.length} نتيجة تانية. اكتب أكتر للتضييق.', style: TextStyle(color: c.mu, fontSize: 12.5)));
                            final e = l[i];
                            return ListTile(
                                onTap: () => Navigator.pop(c, e),
                                title: Text(e.n, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                                subtitle: Text('${gName[e.pri] ?? e.pri} • ${eqName[e.eq] ?? e.eq}', style: TextStyle(color: c.mu, fontSize: 12.5)),
                                trailing: Icon(Icons.add_circle_outline, color: c.ac));
                          }))
                ]))));
  }
}

// ───────────────────────── شريط استكمال الجلسة ─────────────────────────
Widget resumeBanner(BuildContext c) {
  final l = store.db['live'];
  if (l is! Map) return const SizedBox.shrink();
  final done = [for (final e in l['ex'] as List) ...(e['sets'] as List).where((s) => s['done'] == true)].length;
  return card(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.fitness_center, color: c.ac),
          const SizedBox(width: 8),
          Expanded(child: Text('عندك جلسة لسه مفتوحة: ${l['dname']}', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)))
        ]),
        Text('$done مجموعة مكتملة • بدأت ${timeOfMs(l['start'])}', style: TextStyle(color: c.mu, fontSize: 12.5)),
        gap(8),
        Row(children: [
          Expanded(child: btn(c, 'استكمال', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const LivePage())), i: Icons.play_arrow)),
          const SizedBox(width: 8),
          Expanded(child: btn(c, 'تجاهل الجلسة', () => discardLive(c), ghost: true))
        ])
      ]));
}

String timeOfMs(dynamic ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(num0(ms).toInt());
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

// ───────────────────────── صفحة البرامج ─────────────────────────
class ProgramsPage extends StatelessWidget {
  const ProgramsPage({super.key});

  Future<void> _create(BuildContext c) async {
    final nm = TextEditingController();
    var tpl = 'Custom';
    await showModalBottomSheet(
        context: c,
        isScrollControlled: true,
        backgroundColor: c.bg,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (ctx) => StatefulBuilder(
            builder: (ctx2, setS) => Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + MediaQuery.of(ctx2).viewInsets.bottom),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('برنامج جديد', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ctx2.tx)),
                  gap(10),
                  field(ctx2, nm, 'اسم البرنامج'),
                  gap(10),
                  Text('ابدأ من قالب (تقدر تعدّل كل حاجة بعدين):', style: TextStyle(color: ctx2.mu, fontSize: 13)),
                  gap(6),
                  chipsWrap([for (final k in ['Custom', ..._tpl.keys]) pill(ctx2, k == 'Custom' ? 'فاضي' : k, tpl == k, () => setS(() => tpl = k))]),
                  gap(14),
                  btn(ctx2, 'إنشاء', () {
                    final name = nm.text.trim().isEmpty ? (tpl == 'Custom' ? 'برنامجي' : tpl) : nm.text.trim();
                    final p = programFromTemplate(name, tpl);
                    programs.add(p);
                    store.touch();
                    Navigator.pop(ctx2);
                    Navigator.push(c, MaterialPageRoute(builder: (_) => ProgramEditorPage(p['id'])));
                  }, i: Icons.check)
                ]))));
    nm.dispose();
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
        appBar: AppBar(title: const Text('برامج التمرين')),
        body: ListenableBuilder(
            listenable: store,
            builder: (ctx, _) => ListView(padding: const EdgeInsets.all(14), children: [
                  resumeBanner(ctx),
                  btn(ctx, 'برنامج جديد', () => _create(ctx), i: Icons.add),
                  gap(10),
                  if (programs.isEmpty) emptyState(ctx, Icons.fitness_center, 'مفيش برامج لسه', 'اعمل برنامج من قالب أو من الصفر، أو جداولك القديمة هتظهر هنا تلقائيًا.'),
                  for (final p in programs.cast<Map>())
                    card(
                        ctx,
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${p['name']}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ctx.tx)),
                          Text('${(p['days'] as List).length} أيام • ${p['mode'] == 'fixed' ? 'أيام أسبوعية ثابتة' : 'بالترتيب (مرن)'}', style: TextStyle(color: ctx.mu, fontSize: 12.5)),
                          gap(10),
                          Row(children: [
                            Expanded(child: btn(ctx, 'جدولي', () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => SchedulePage(p['id']))), i: Icons.view_agenda)),
                            const SizedBox(width: 8),
                            Expanded(child: btn(ctx, 'تعديل', () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => ProgramEditorPage(p['id']))), ghost: true, i: Icons.edit))
                          ]),
                          Row(children: [
                            TextButton.icon(
                                onPressed: () {
                                  programs.add(_copyProgram(p));
                                  store.touch();
                                },
                                icon: Icon(Icons.copy, size: 18, color: ctx.mu),
                                label: Text('نسخ', style: TextStyle(color: ctx.mu))),
                            TextButton.icon(
                                onPressed: () async {
                                  final ok = await _confirm(ctx, 'حذف «${p['name']}»؟', 'هيتحذف البرنامج بس. سجل تمارينك السابق مش هيتأثر.');
                                  if (ok) {
                                    programs.remove(p);
                                    store.touch();
                                  }
                                },
                                icon: Icon(Icons.delete_outline, size: 18, color: ctx.mu),
                                label: Text('حذف', style: TextStyle(color: ctx.mu)))
                          ])
                        ])),
                  gap(8),
                  btn(ctx, 'سجل الجلسات', () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => const SessionsPage())), ghost: true, i: Icons.history),
                  gap(30)
                ])));
  }
}

Future<bool> _confirm(BuildContext c, String t, String body, {String ok = 'حذف'}) async {
  final r = await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(title: Text(t), content: Text(body), actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok, style: const TextStyle(color: kBad)))
          ]));
  return r == true;
}

// ───────────────────────── جدولي (My Workout Schedule) ─────────────────────────
class SchedulePage extends StatelessWidget {
  final dynamic pid;
  const SchedulePage(this.pid, {super.key});

  @override
  Widget build(BuildContext c) {
    return Scaffold(
        appBar: AppBar(title: const Text('جدولي')),
        body: ListenableBuilder(
            listenable: store,
            builder: (ctx, _) {
              final p = programById(pid);
              if (p == null) return emptyState(ctx, Icons.search_off, 'البرنامج مش موجود', '');
              final days = (p['days'] as List).cast<Map>();
              final fixed = p['mode'] == 'fixed';
              final nxt = days.isEmpty ? 0 : num0(p['next']).toInt() % days.length;
              final wd = DateTime.now().weekday;
              const dn = {6: 'السبت', 7: 'الأحد', 1: 'الإثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة'};
              return ListView(padding: const EdgeInsets.all(14), children: [
                resumeBanner(ctx),
                Text('${p['name']}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ctx.tx)),
                gap(8),
                segCtl(ctx, ['مرن (بالترتيب)', 'أيام أسبوعية ثابتة'], fixed ? 1 : 0, (i) {
                  p['mode'] = i == 1 ? 'fixed' : 'flex';
                  store.touch();
                }),
                Text(fixed ? 'كل يوم مربوط بيوم في الأسبوع (حدّده من التعديل).' : 'من غير ارتباط بأيام الأسبوع: بتكمل على الترتيب من آخر يوم نفذته.', style: TextStyle(color: ctx.mu, fontSize: 12.5)),
                gap(10),
                if (days.isEmpty) emptyState(ctx, Icons.add_circle_outline, 'مفيش أيام', 'ضيف أيام وتمارين من «تعديل».', action: 'تعديل البرنامج', onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => ProgramEditorPage(pid)))),
                for (var i = 0; i < days.length; i++)
                  Builder(builder: (_) {
                    final d = days[i];
                    final exs = (d['ex'] as List);
                    final isNext = !fixed && i == nxt;
                    final isToday = fixed && d['dow'] == wd;
                    final last = lastDone(p, d);
                    final mus = dayMuscles(d);
                    return TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: Duration(milliseconds: 300 + i * 60),
                        builder: (_, v, ch) => Opacity(opacity: v, child: ch),
                        child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: ctx.c1, borderRadius: BorderRadius.circular(18), border: Border.all(color: (isNext || isToday) ? kAc : ctx.ln, width: (isNext || isToday) ? 1.6 : 1)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text('${d['name']}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ctx.tx))),
                                if (isNext) _badge(ctx, 'التالي'),
                                if (isToday) _badge(ctx, 'النهاردة'),
                                if (fixed && d['dow'] != null && !isToday) _badge(ctx, dn[d['dow']] ?? '', mute: true)
                              ]),
                              gap(4),
                              Text('${exs.length} تمرين${mus.isEmpty ? '' : ' • ${mus.join('، ')}'}', style: TextStyle(color: ctx.mu, fontSize: 13)),
                              Text(last == null ? 'لسه ما اتنفذش' : 'آخر مرة: $last (${agoText(last)})', style: TextStyle(color: ctx.mu, fontSize: 12.5)),
                              gap(10),
                              btn(ctx, 'ابدأ التمرين', exs.isEmpty ? () => ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('اليوم ده فاضي. ضيف تمارين من «تعديل».'))) : () => startWorkout(ctx, p, d), i: Icons.play_arrow)
                            ])));
                  }),
                gap(6),
                btn(ctx, 'تعديل البرنامج', () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => ProgramEditorPage(pid))), ghost: true, i: Icons.edit),
                gap(30)
              ]);
            }));
  }

  Widget _badge(BuildContext c, String t, {bool mute = false}) => Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: mute ? c.c2 : kAc.withOpacity(.18), borderRadius: BorderRadius.circular(10)),
      child: Text(t, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: mute ? c.mu : c.ac)));
}

// ───────────────────────── محرر البرنامج ─────────────────────────
class ProgramEditorPage extends StatelessWidget {
  final dynamic pid;
  const ProgramEditorPage(this.pid, {super.key});

  @override
  Widget build(BuildContext c) {
    return Scaffold(
        appBar: AppBar(title: const Text('تعديل البرنامج')),
        body: ListenableBuilder(
            listenable: store,
            builder: (ctx, _) {
              final p = programById(pid);
              if (p == null) return emptyState(ctx, Icons.search_off, 'البرنامج مش موجود', '');
              final days = (p['days'] as List).cast<Map>();
              return ListView(padding: const EdgeInsets.all(14), children: [
                TextFormField(
                    key: ValueKey('pn${p['id']}'),
                    initialValue: '${p['name']}',
                    onChanged: (v) {
                      p['name'] = v;
                      store.saveQuiet();
                    },
                    style: TextStyle(color: ctx.tx, fontSize: 18, fontWeight: FontWeight.w800),
                    decoration: InputDecoration(labelText: 'اسم البرنامج', filled: true, fillColor: ctx.c2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
                gap(12),
                for (var di = 0; di < days.length; di++) _dayCard(ctx, p, days, di),
                btn(ctx, 'يوم جديد', () {
                  (p['days'] as List).add(newDay('يوم ${days.length + 1}'));
                  store.touch();
                }, i: Icons.add),
                gap(40)
              ]);
            }));
  }

  Widget _dayCard(BuildContext c, Map p, List<Map> days, int di) {
    final d = days[di];
    final exs = d['ex'] as List;
    final mus = dayMuscles(d);
    const dn = {6: 'سبت', 7: 'أحد', 1: 'إثنين', 2: 'ثلاثاء', 3: 'أربع', 4: 'خميس', 5: 'جمعة'};
    return card(
        c,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: TextFormField(
                    key: ValueKey('dn${d['id']}'),
                    initialValue: '${d['name']}',
                    onChanged: (v) {
                      d['name'] = v;
                      store.saveQuiet();
                    },
                    style: TextStyle(color: c.tx, fontWeight: FontWeight.w800, fontSize: 16),
                    decoration: const InputDecoration(hintText: 'اسم اليوم (Push / Upper A…)', border: InputBorder.none))),
            PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: c.mu),
                onSelected: (v) async {
                  final l = p['days'] as List;
                  if (v == 'dup') {
                    l.insert(di + 1, _copyDay(d));
                  } else if (v == 'up' && di > 0) {
                    l.insert(di - 1, l.removeAt(di));
                  } else if (v == 'down' && di < l.length - 1) {
                    l.insert(di + 1, l.removeAt(di));
                  } else if (v == 'del') {
                    if (exs.isEmpty || await _confirm(c, 'حذف «${d['name']}»؟', 'هيتحذف اليوم وتمارينه من البرنامج. جلساتك السابقة مش هتتأثر.')) l.remove(d);
                  }
                  store.touch();
                },
                itemBuilder: (_) => const [
                      PopupMenuItem(value: 'dup', child: Text('نسخ اليوم')),
                      PopupMenuItem(value: 'up', child: Text('تحريك لفوق')),
                      PopupMenuItem(value: 'down', child: Text('تحريك لتحت')),
                      PopupMenuItem(value: 'del', child: Text('حذف اليوم'))
                    ])
          ]),
          if (mus.isNotEmpty) Text('العضلات: ${mus.join('، ')}', style: TextStyle(color: c.mu, fontSize: 12.5)),
          if (p['mode'] == 'fixed') ...[
            gap(6),
            chipsWrap([for (final e in dn.entries) pill(c, e.value, d['dow'] == e.key, () {
                  d['dow'] = d['dow'] == e.key ? null : e.key;
                  store.touch();
                })])
          ],
          gap(8),
          if (exs.isEmpty) Text('مفيش تمارين. ضيف من المكتبة.', style: TextStyle(color: c.mu)),
          ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorder: (a, b) {
                if (b > a) b -= 1;
                exs.insert(b, exs.removeAt(a));
                store.touch();
              },
              children: [
                for (var i = 0; i < exs.length; i++)
                  Container(
                      key: ValueKey(exs[i]['id']),
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                          dense: true,
                          onTap: () => _editEx(c, exs[i] as Map, exs),
                          leading: ReorderableDragStartListener(index: i, child: Icon(Icons.drag_handle, color: c.mu)),
                          title: Text('${exs[i]['n']}${exs[i]['ss'] == true ? '  ⇄ سوبر سيت' : ''}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                          subtitle: Text(
                              '${exs[i]['sets']} × ${exs[i]['reps']} • راحة ${exs[i]['rest']}ث${BY['${exs[i]['n']}'] != null ? ' • ${gName[BY['${exs[i]['n']}']!.pri] ?? ''}' : ''}${'${exs[i]['note']}'.isNotEmpty ? ' • 📝' : ''}',
                              style: TextStyle(color: c.mu, fontSize: 12)),
                          trailing: IconButton(
                              icon: Icon(Icons.close, color: c.mu, size: 20),
                              onPressed: () {
                                exs.removeAt(i);
                                store.touch();
                              })))
              ]),
          gap(4),
          btn(c, 'إضافة تمرين', () async {
            final e = await pickExercise(c);
            if (e == null) return;
            exs.add(newPex(e.n));
            store.touch();
          }, ghost: true, i: Icons.add)
        ]));
  }

  void _editEx(BuildContext c, Map x, List exs) {
    final reps = TextEditingController(text: '${x['reps']}');
    final note = TextEditingController(text: '${x['note']}');
    showModalBottomSheet(
        context: c,
        isScrollControlled: true,
        backgroundColor: c.bg,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (ctx) => StatefulBuilder(
            builder: (ctx2, setS) => Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + MediaQuery.of(ctx2).viewInsets.bottom),
                child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${x['n']}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ctx2.tx)),
                  gap(12),
                  Row(children: [
                    Text('المجموعات', style: TextStyle(color: ctx2.mu)),
                    const Spacer(),
                    IconButton(onPressed: () => setS(() => x['sets'] = (num0(x['sets']).toInt() - 1).clamp(1, 20)), icon: const Icon(Icons.remove_circle_outline)),
                    Text('${x['sets']}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ctx2.tx)),
                    IconButton(onPressed: () => setS(() => x['sets'] = (num0(x['sets']).toInt() + 1).clamp(1, 20)), icon: const Icon(Icons.add_circle_outline))
                  ]),
                  field(ctx2, reps, 'التكرارات المستهدفة (مثال 8-12)'),
                  gap(10),
                  Text('الراحة بين المجموعات', style: TextStyle(color: ctx2.mu)),
                  gap(6),
                  chipsWrap([for (final s in const [0, 30, 45, 60, 90, 120, 180, 240]) pill(ctx2, s == 0 ? 'بدون' : '${s}ث', num0(x['rest']).toInt() == s, () => setS(() => x['rest'] = s))]),
                  gap(10),
                  field(ctx2, note, 'ملاحظات التمرين (اختياري)'),
                  SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('سوبر سيت مع التمرين اللي بعده'),
                      subtitle: const Text('من غير راحة بين التمرينين'),
                      value: x['ss'] == true,
                      onChanged: (v) => setS(() => x['ss'] = v)),
                  gap(6),
                  btn(ctx2, 'تم', () {
                    x['reps'] = reps.text.trim().isEmpty ? '8-12' : reps.text.trim();
                    x['note'] = note.text.trim();
                    store.touch();
                    Navigator.pop(ctx2);
                  }, i: Icons.check),
                  gap(6),
                  btn(ctx2, 'معلومات التمرين', () {
                    final e = BY['${x['n']}'];
                    if (e != null) showEx(c, e);
                  }, ghost: true, i: Icons.info_outline)
                ])))));
  }
}
