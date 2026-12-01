import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'anat.dart';
import 'data.dart';
import 'store.dart';
import 'ui.dart';

void showEx(BuildContext c, Ex e) {
  showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => ExSheet(e, c));
}

class ExSheet extends StatelessWidget {
  final Ex e;
  final BuildContext parent;
  const ExSheet(this.e, this.parent, {super.key});

  @override
  Widget build(BuildContext c) {
    final d = PT[e.pt]!;
    final seen = <String>{e.eq};
    final alts = <Ex>[];
    final cand = EXS.where((x) => x.id != e.id && x.pri == e.pri).toList()
      ..sort((a, b) => (homeEq.contains(b.eq) ? 1 : 0) - (homeEq.contains(a.eq) ? 1 : 0));
    for (final x in cand) {
      if (!seen.contains(x.eq) && alts.length < 4) {
        seen.add(x.eq);
        alts.add(x);
      }
    }
    Widget dot(Color col, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(t, style: TextStyle(fontSize: 13, color: c.tx))
        ]);
    return SizedBox(
        height: MediaQuery.of(c).size.height * .92,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(child: Text(e.n, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.tx))),
            IconButton(onPressed: () => Navigator.pop(c), icon: Icon(Icons.close, color: c.mu))
          ]),
          Text('${grpOf[e.pri]} • ${eqName[e.eq]} • ${lvName[e.lv]} • ${d.n}', style: TextStyle(color: c.mu, fontSize: 13)),
          gap(10),
          Viewer(e.pt, [e.pri], e.sec),
          gap(10),
          Wrap(spacing: 16, runSpacing: 6, children: [
            dot(const Color(0xFFFF4D6D), 'أساسية: ${gName[e.pri]}'),
            if (e.sec.isNotEmpty) dot(const Color(0xFFFFB020), 'ثانوية: ${e.sec.map((s) => gName[s]).join('، ')}')
          ]),
          h2(c, 'طريقة الأداء'),
          for (var i = 0; i < d.steps.length; i++)
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('${i + 1}. ${d.steps[i]}', style: TextStyle(color: c.tx, height: 1.5))),
          h2(c, 'أخطاء شائعة'),
          for (final m in d.mist) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $m', style: TextStyle(color: c.mu))),
          if (alts.isNotEmpty) ...[
            h2(c, 'بدائل لو الجهاز مش موجود'),
            chipsWrap([
              for (final x in alts)
                pill(c, '${x.n} (${eqName[x.eq]})', false, () {
                  Navigator.pop(c);
                  showEx(parent, x);
                })
            ])
          ],
          gap(16),
          row2(
              btn(c, 'فيديو الشرح', () => launchUrl(Uri.parse('https://www.youtube.com/results?search_query=${Uri.encodeComponent('${e.n} exercise form')}'), mode: LaunchMode.externalApplication),
                  ghost: true, i: Icons.ondemand_video),
              btn(c, 'سجّل الآن', () {
                store.curEx = e.n;
                Navigator.pop(c);
                store.go(0);
              }, i: Icons.check))
        ]));
  }
}

class Preset {
  final String n;
  final List<List<dynamic>> d;
  const Preset(this.n, this.d);
}

const presets = [
  Preset('دفع / سحب / أرجل (6 أيام)', [
    ['دفع', ['بنش برس بار', 'بنش مائل دمبل', 'ضغط أكتاف دمبل', 'رفرفة جانبي دمبل', 'ترايسبس بوش داون']],
    ['سحب', ['ديدلفت', 'سحب علوي', 'تجديف دمبل', 'باي بار', 'هامر كيرل']],
    ['أرجل', ['سكوات بار', 'ليج برس', 'رومانيان ديدلفت', 'ليج كيرل راقد', 'رفع سمانة واقف']]
  ]),
  Preset('علوي / سفلي (4 أيام)', [
    ['علوي', ['بنش برس بار', 'تجديف بار', 'ضغط أكتاف دمبل', 'سحب علوي', 'باي دمبل', 'ترايسبس بوش داون']],
    ['سفلي', ['سكوات بار', 'رومانيان ديدلفت', 'ليج برس', 'ليج كيرل جالس', 'رفع سمانة جالس', 'كرانش']]
  ]),
  Preset('جسم كامل (3 أيام)', [
    ['يوم أ', ['سكوات بار', 'بنش برس بار', 'تجديف دمبل', 'بلانك']],
    ['يوم ب', ['ديدلفت', 'ضغط أكتاف دمبل', 'سحب علوي', 'كرانش']],
    ['يوم ج', ['ليج برس', 'بنش مائل دمبل', 'تجديف بار', 'باي دمبل', 'ترايسبس بوش داون']]
  ]),
  Preset('منزلي بدون أدوات (3 أيام)', [
    ['صدر وذراع', ['ضغط (Push-up)', 'ضغط مائل (يدين مرتفعتين)', 'ضغط دايموند', 'ديبس على كرسي']],
    ['أرجل وبطن', ['سكوات وزن الجسم', 'لانجز وزن الجسم', 'جلوت بريدج', 'رفع سمانة وزن الجسم', 'بلانك', 'رفع أرجل']],
    ['جسم كامل وكارديو', ['بيربي', 'ماونتن كلايمبرز', 'جامبينج جاكس', 'هاي نيز', 'كرانش']]
  ])
];

const _u = [['chest', 2], ['back', 2], ['shoulders', 1], ['biceps', 1], ['triceps', 1]];
const _lw = [['quads', 2], ['hams', 1], ['glutes', 1], ['calves', 1], ['abs', 1]];
const _pu = [['chest', 2], ['shoulders', 2], ['triceps', 2]];
const _pl = [['back', 3], ['biceps', 2]];
const _lg = [['quads', 2], ['hams', 1], ['glutes', 1], ['calves', 1]];
const _ar = [['biceps', 2], ['triceps', 2], ['forearms', 1], ['abs', 2]];
const Map<int, List<List<dynamic>>> splits = {
  3: [
    ['جسم كامل أ', [['chest', 1], ['back', 1], ['quads', 1], ['shoulders', 1], ['abs', 1]]],
    ['جسم كامل ب', [['back', 1], ['chest', 1], ['hams', 1], ['biceps', 1], ['triceps', 1]]],
    ['جسم كامل ج', [['quads', 1], ['back', 1], ['shoulders', 1], ['glutes', 1], ['abs', 1]]]
  ],
  4: [['علوي أ', _u], ['سفلي أ', _lw], ['علوي ب', _u], ['سفلي ب', _lw]],
  5: [['دفع', _pu], ['سحب', _pl], ['أرجل', _lg], ['علوي', _u], ['ذراع وبطن', _ar]],
  6: [['دفع أ', _pu], ['سحب أ', _pl], ['أرجل أ', _lg], ['دفع ب', _pu], ['سحب ب', _pl], ['أرجل ب', _lg]]
};

class WorkPage extends StatefulWidget {
  const WorkPage({super.key});
  @override
  State<WorkPage> createState() => _WS();
}

class _WS extends State<WorkPage> {
  final q = TextEditingController();
  String gf = 'الكل', eqf = 'all', lvf = '0';

  List<Widget> _lib(BuildContext c) {
    final s = q.text.trim();
    final L = EXS.where((e) =>
        (s.isEmpty || e.n.contains(s)) &&
        (gf == 'الكل' || grpOf[e.pri] == gf) &&
        (lvf == '0' || e.lv.toString() == lvf) &&
        (eqf == 'all' || (eqf == 'home' ? homeEq.contains(e.eq) : e.eq == eqf))).toList();
    return [
      field(c, q, 'ابحث عن تمرين...', on: (_) => setState(() {})),
      gap(8),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [for (final g in groups) Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, g, g == gf, () => setState(() => gf = g)))])),
      gap(8),
      row2(drop(c, eqf, {'all': 'كل الأجهزة', 'home': 'منزلي', ...eqName}, (v) => setState(() => eqf = v)),
          drop(c, lvf, {'0': 'كل المستويات', '1': 'مبتدئ', '2': 'متوسط', '3': 'متقدم'}, (v) => setState(() => lvf = v))),
      gap(6),
      Text('${L.length} تمرين', style: TextStyle(color: c.mu, fontSize: 13)),
      gap(6),
      for (final e in L)
        itemRow(c, e.n, '${gName[e.pri]}${e.sec.isEmpty ? '' : ' • ${e.sec.map((x) => gName[x]).join('، ')}'}', [eqName[e.eq]!, lvName[e.lv]], () => showEx(c, e),
            i: e.pri == 'full' ? Icons.bolt : Icons.fitness_center)
    ];
  }

  List<Widget> _rts(BuildContext c) {
    final mine = (store.db['routines'] as List);
    final all = <Map<String, dynamic>>[
      for (final p in presets) {'n': p.n, 'd': p.d, 'pre': true},
      for (final r in mine) Map<String, dynamic>.from(r as Map)
    ];
    return [
      row2(tile(c, Icons.auto_awesome, 'جدول تلقائي ذكي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const AutoPage()))),
          tile(c, Icons.add, 'جدول يدوي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const EditorPage())))),
      gap(12),
      for (var ri = 0; ri < all.length; ri++)
        card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${all[ri]['n']}', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
          if (all[ri]['note'] != null) Text('${all[ri]['note']}', style: TextStyle(color: c.mu, fontSize: 13)),
          for (final d in (all[ri]['d'] as List)) ...[
            gap(12),
            Row(children: [
              Expanded(child: Text('${d[0]}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
              SizedBox(
                  width: 110,
                  child: btn(c, 'ابدأ اليوم', () {
                    store.db['plan'] = {'t': '${all[ri]['n']} — ${d[0]}', 'ex': List<String>.from(d[1] as List)};
                    store.touch();
                    store.go(0);
                  }, ghost: true))
            ]),
            gap(6),
            chipsWrap([
              for (final n in (d[1] as List).cast<String>()) pill(c, n, false, () {
                if (BY.containsKey(n)) showEx(c, BY[n]!);
              })
            ])
          ],
          if (all[ri]['pre'] != true)
            TextButton.icon(
                onPressed: () {
                  mine.removeAt(ri - presets.length);
                  store.touch();
                },
                icon: Icon(Icons.delete_outline, color: c.mu),
                label: Text('حذف الجدول', style: TextStyle(color: c.mu)))
        ]))
    ];
  }

  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.all(14), children: [
        hdr(c, 'التمارين'),
        segCtl(c, ['المكتبة', 'جداولي'], store.wseg, (i) => store.go(1, w: i)),
        ...(store.wseg == 0 ? _lib(c) : _rts(c))
      ]);
}

class Slot {
  final int di;
  final String m;
  final int n;
  final List<String> got = [];
  List<Ex>? c, fb;
  int ph = 0, ci = 0;
  Slot(this.di, this.m, this.n);
}

class AutoPage extends StatefulWidget {
  const AutoPage({super.key});
  @override
  State<AutoPage> createState() => _AS();
}

class _AS extends State<AutoPage> {
  int days = 4, level = 2, stage = 0, qn = 0, i = 0;
  final eq = <String, bool>{'none': true};
  final used = <String>{};
  final sl = <Slot>[];
  Ex? ask;

  void go() {
    sl.clear();
    used.clear();
    eq
      ..clear()
      ..['none'] = true;
    final sp = splits[days]!;
    for (var di = 0; di < sp.length; di++) {
      for (final mc in (sp[di][1] as List)) {
        sl.add(Slot(di, mc[0] as String, mc[1] as int));
      }
    }
    i = 0;
    qn = 0;
    step();
  }

  void step() {
    while (i < sl.length) {
      final s = sl[i];
      if (s.got.length >= s.n) {
        i++;
        continue;
      }
      s.c ??= EXS.where((e) => e.pri == s.m && e.lv <= level).toList();
      s.fb ??= s.c!.where((e) => e.eq == 'db' || e.eq == 'none').toList();
      final list = s.ph == 1 ? s.fb! : s.c!;
      if (s.ci >= list.length) {
        if (s.ph == 0) {
          s.ph = 1;
          s.ci = 0;
          continue;
        }
        i++;
        continue;
      }
      final e = list[s.ci];
      if (used.contains(e.n)) {
        s.ci++;
        continue;
      }
      if (!eq.containsKey(e.eq)) {
        ask = e;
        setState(() => stage = 1);
        return;
      }
      s.ci++;
      if (eq[e.eq] == true) {
        s.got.add(e.n);
        used.add(e.n);
      }
    }
    setState(() => stage = 2);
  }

  void answer(bool v) {
    eq[ask!.eq] = v;
    qn++;
    step();
  }

  List<List<dynamic>> result() {
    final sp = splits[days]!;
    return [
      for (var d = 0; d < sp.length; d++) [sp[d][0], [for (final s in sl.where((s) => s.di == d)) ...s.got]]
    ];
  }

  @override
  Widget build(BuildContext c) {
    Widget body;
    if (stage == 0) {
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('اختار أيامك ومستواك، وبعدها هسألك عن الأجهزة المتاحة بالجيم (كل جهاز مرة واحدة بس).', style: TextStyle(color: c.mu)),
        h2(c, 'كام يوم في الأسبوع؟'),
        chipsWrap([for (final n in [3, 4, 5, 6]) pill(c, '$n أيام', days == n, () => setState(() => days = n))]),
        h2(c, 'مستواك'),
        chipsWrap([for (final n in [1, 2, 3]) pill(c, lvName[n], level == n, () => setState(() => level = n))]),
        gap(20),
        btn(c, 'ابدأ', go)
      ]);
    } else if (stage == 1) {
      final s = sl[i];
      body = Column(children: [
        gap(20),
        Text('سؤال ${qn + 1} — لتمارين ${gName[s.m]}', style: TextStyle(color: c.mu)),
        gap(12),
        Text('هل عندك «${eqName[ask!.eq]}» في الجيم؟', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.tx)),
        gap(8),
        Text('علشان نضيف: ${ask!.n}', style: TextStyle(color: c.mu)),
        gap(24),
        row2(btn(c, 'مش موجود', () => answer(false), ghost: true), btn(c, 'موجود', () => answer(true)))
      ]);
    } else {
      final res = result();
      final miss = <String>{for (final s in sl) if (s.got.length < s.n) gName[s.m]!};
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('جدولك جاهز ($days أيام)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.tx)),
        for (final d in res) ...[
          h2(c, '${d[0]}'),
          chipsWrap([for (final n in (d[1] as List).cast<String>()) pill(c, n, false, () => showEx(c, BY[n]!))])
        ],
        if (miss.isNotEmpty) ...[
          gap(12),
          Text('مفيش تمارين كفاية لـ ${miss.join('، ')} بالأجهزة المتاحة. ممكن تضيف دمبل أو بار وتعيد الجدول.', style: const TextStyle(color: kAc))
        ],
        gap(10),
        Text('الحجم المقترح: 3–4 مجموعات × 8–12 تكرار، راحة 60–90 ثانية.', style: TextStyle(color: c.mu, fontSize: 13)),
        gap(16),
        row2(btn(c, 'إعادة', () => setState(() => stage = 0), ghost: true), btn(c, 'حفظ الجدول', () {
          (store.db['routines'] as List).add({'n': 'جدولي الذكي ($days أيام — ${lvName[level]})', 'note': '3–4 مجموعات × 8–12 تكرار، راحة 60–90 ث', 'd': [for (final d in res) if ((d[1] as List).isNotEmpty) d]});
          store.touch();
          Navigator.pop(c);
          store.go(1, w: 1);
        }))
      ]);
    }
    return Scaffold(appBar: AppBar(title: const Text('جدول تلقائي')), body: ListView(padding: const EdgeInsets.all(14), children: [body]));
  }
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override
  State<EditorPage> createState() => _ES();
}

class _Day {
  final TextEditingController n = TextEditingController();
  final List<String> ex = [];
  String sel = EXS.first.n;
}

class _ES extends State<EditorPage> {
  final name = TextEditingController();
  final days = <_Day>[_Day()];

  @override
  Widget build(BuildContext c) {
    final names = {for (final e in EXS) e.n: '${e.n} (${grpOf[e.pri]})'};
    return Scaffold(
        appBar: AppBar(title: const Text('جدول جديد')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          field(c, name, 'اسم الجدول'),
          for (final d in days) ...[
            gap(14),
            field(c, d.n, 'اسم اليوم (مثال: صدر)'),
            gap(6),
            chipsWrap([for (final n in d.ex) pill(c, '$n ×', false, () => setState(() => d.ex.remove(n)))]),
            gap(6),
            Row(children: [
              Expanded(child: drop(c, d.sel, names, (v) => setState(() => d.sel = v))),
              const SizedBox(width: 8),
              SizedBox(width: 70, child: btn(c, '+', () => setState(() => d.ex.add(d.sel))))
            ])
          ],
          gap(14),
          row2(btn(c, '+ يوم', () => setState(() => days.add(_Day())), ghost: true), btn(c, 'حفظ', () {
            final ds = [for (var i = 0; i < days.length; i++) if (days[i].ex.isNotEmpty) [days[i].n.text.trim().isEmpty ? 'يوم ${i + 1}' : days[i].n.text.trim(), List<String>.from(days[i].ex)]];
            if (name.text.trim().isEmpty || ds.isEmpty) {
              ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اكتب اسم الجدول وأضف تمارين')));
              return;
            }
            (store.db['routines'] as List).add({'n': name.text.trim(), 'd': ds});
            store.touch();
            Navigator.pop(c);
          }))
        ]));
  }
}
