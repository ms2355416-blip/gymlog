import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'anat.dart';
import 'anim.dart';
import 'anim_map.dart';
import 'data.dart';
import 'names.dart';
import 'search.dart';
import 'muscle.dart';
import 'store.dart';
import 'ui.dart';
import 'wx.dart';
import 'thumb.dart';
import 'program.dart' show ProgramsPage;

bool isFav(Ex e) => (store.db['favEx'] as List).contains(e.n);

Future<String?> _ask(BuildContext c, String title) {
  final t = TextEditingController();
  return showDialog<String>(
      context: c,
      builder: (ctx) => AlertDialog(
              title: Text(title),
              content: TextField(controller: t, autofocus: true),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                TextButton(onPressed: () => Navigator.pop(ctx, t.text.trim()), child: const Text('تم'))
              ]));
}

Future<void> addToRoutine(BuildContext c, Ex e) async {
  final rs = store.db['routines'] as List;
  final ri = await showModalBottomSheet<int>(
      context: c,
      backgroundColor: c.bg,
      builder: (ctx) => SafeArea(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
            Padding(padding: const EdgeInsets.all(8), child: Text('اختر الجدول', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ctx.tx))),
            for (var i = 0; i < rs.length; i++)
              ListTile(leading: const Icon(Icons.list_alt, color: kAc), title: Text('${(rs[i] as Map)['n']}'), onTap: () => Navigator.pop(ctx, i)),
            ListTile(leading: const Icon(Icons.add, color: kAc), title: const Text('جدول جديد'), onTap: () => Navigator.pop(ctx, -1))
          ])));
  if (ri == null || !c.mounted) return;
  Map r;
  if (ri == -1) {
    final nm = await _ask(c, 'اسم الجدول الجديد');
    if (nm == null || nm.isEmpty) return;
    r = {'n': nm, 'd': []};
    rs.add(r);
  } else {
    r = rs[ri] as Map;
  }
  final days = r['d'] as List;
  if (!c.mounted) return;
  final di = await showModalBottomSheet<int>(
      context: c,
      backgroundColor: c.bg,
      builder: (ctx) => SafeArea(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
            Padding(padding: const EdgeInsets.all(8), child: Text('اختر اليوم', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ctx.tx))),
            for (var i = 0; i < days.length; i++)
              ListTile(leading: const Icon(Icons.today, color: kAc), title: Text('${(days[i] as List)[0]}'), onTap: () => Navigator.pop(ctx, i)),
            ListTile(leading: const Icon(Icons.add, color: kAc), title: const Text('يوم جديد'), onTap: () => Navigator.pop(ctx, -1))
          ])));
  if (di == null || !c.mounted) return;
  List day;
  if (di == -1) {
    final dn = await _ask(c, 'اسم اليوم (مثال: صدر)');
    if (dn == null || dn.isEmpty) return;
    day = [dn, [], '', []];
    days.add(day);
  } else {
    day = days[di] as List;
  }
  if (day.length < 3) day.add('');
  if (day.length < 4) day.add([]);
  (day[1] as List).add(e.n);
  (day[3] as List).add({'ex': e.n, 'reps': '', 'w': '', 'm': gName[e.pri] ?? ''});
  store.touch();
  if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('اتضاف «${e.n}» إلى ${r['n']} — ${day[0]}')));
}

void showEx(BuildContext c, Ex e) {
  showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => ExSheet(e, c));
}

class ExSheet extends StatefulWidget {
  final Ex e;
  final BuildContext parent;
  const ExSheet(this.e, this.parent, {super.key});
  @override
  State<ExSheet> createState() => _XS();
}

class _XS extends State<ExSheet> {
  late bool real = kExerciseAnim.containsKey(widget.e.n); // الفيديو المحلي يظهر الأول لو موجود

  Widget info(BuildContext c, String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 105, child: Text(l, style: TextStyle(color: c.mu, fontSize: 13))),
        Expanded(child: Text(v, style: TextStyle(color: c.tx, height: 1.4)))
      ]));

  @override
  Widget build(BuildContext c) {
    final e = widget.e;
    final d = PT[e.pt]!;
    final seen = <String>{e.eq};
    final alts = <Ex>[];
    final cand = EXS.where((x) => x.id != e.id && x.pri == e.pri && x.cat == e.cat).toList()
      ..sort((a, b) => (homeEq.contains(b.eq) ? 1 : 0) - (homeEq.contains(a.eq) ? 1 : 0));
    for (final x in cand) {
      if (!seen.contains(x.eq) && alts.length < 4) {
        seen.add(x.eq);
        alts.add(x);
      }
    }
    final fn = funcOf[e.cat.isEmpty ? e.pri : e.cat] ?? '';
    Widget dot(Color col, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(t, style: TextStyle(fontSize: 13, color: c.tx))
        ]);
    final fav = isFav(e);
    final hist = store.sets.where((s) => s['ex'] == e.n).toList();
    var lastD = '', lastSets = '', bestW = '', e1rm = '';
    if (hist.isNotEmpty) {
      lastD = hist.last['date'] as String;
      lastSets = hist.where((s) => s['date'] == lastD).map((s) => '${s['w']}×${s['r']}').join('  ');
      var bw = 0.0, be = 0.0;
      for (final s in hist) {
        final wv = num0(s['w']), rv = num0(s['r']);
        if (wv > bw) bw = wv;
        final xv = wv * (1 + rv / 30);
        if (xv > be) be = xv;
      }
      bestW = bw.toStringAsFixed(1);
      e1rm = be.toStringAsFixed(1);
    }
    return SizedBox(
        height: MediaQuery.of(c).size.height * .92,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.n, style: TextStyle(fontFamily: kHead, fontSize: 20, fontWeight: FontWeight.w800, color: c.tx)),
              Text(e.en, style: TextStyle(color: c.mu, fontSize: 14)),
              if (exAlt[e.n] != null) Text('أسماء تانية: ${exAlt[e.n]!.join('، ')}', style: TextStyle(color: c.mu, fontSize: 13, height: 1.6))
            ])),
            IconButton(
                onPressed: () {
                  final l = store.db['favEx'] as List;
                  if (fav) {
                    l.remove(e.n);
                  } else {
                    l.add(e.n);
                  }
                  store.touch();
                  setState(() {});
                },
                icon: Icon(fav ? Icons.star : Icons.star_border, color: kAc)),
            IconButton(onPressed: () => Navigator.pop(c), icon: Icon(Icons.close, color: c.mu))
          ]),
          gap(10),
          if (e.cat == 'jaw')
            Text('تمارين الفك للتحكم والراحة بس: مش بتغيّر شكل عظم الفك ولا بتشيل دهون تحت الذقن. اعملها بخفة، ووقّف لو فيه ألم أو طقطقة أو قفلة في الفك واسأل دكتور أسنان.', style: TextStyle(color: c.tx, height: 1.6))
          else ...[
            segCtl(c, ['مجسم 3D', 'أنيميشن حقيقي'], real ? 1 : 0, (i) => setState(() => real = i == 1)),
            if (real) kExerciseAnim[e.n] != null ? LocalAnim(kExerciseAnim[e.n]!, key: ValueKey(e.n)) : WxGif(e.en) else Viewer(e.pt, [e.pri], e.sec, eq: e.eq, name: e.n),
          ],
          if (e.cat == 'tendon')
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('الأوتار بتتقوى ببطء: ابدأ خفيف وزوّد بالتدريج. لو عندك إصابة أو ألم مستمر أو بيزيد تاني يوم، ارجع لدكتور أو أخصائي علاج طبيعي.', style: TextStyle(color: c.tx, height: 1.6))),
          gap(10),
          Wrap(spacing: 16, runSpacing: 6, children: [
            dot(const Color(0xFFFF4D6D), 'أساسية: ${gName[e.pri]}'),
            if (e.sec.isNotEmpty) dot(const Color(0xFFFFB020), 'ثانوية: ${e.sec.map((s) => gName[s]).join('، ')}')
          ]),
          h2(c, 'بيانات التمرين'),
          card(c, Column(children: [
            info(c, 'العضلة الأساسية', gName[e.pri] ?? ''),
            info(c, 'العضلات المساعدة', e.sec.isEmpty ? '—' : e.sec.map((s) => gName[s]).join('، ')),
            info(c, 'الوظيفة', fn),
            info(c, 'المعدات', eqName[e.eq] ?? ''),
            info(c, 'المستوى', lvName[e.lv]),
            info(c, 'نوع الحركة', mvOf[e.pt] ?? '')
          ])),
          if (hist.isNotEmpty) ...[
            h2(c, 'أدائك السابق'),
            card(c, Column(children: [
              info(c, 'آخر مرة', '$lastD: $lastSets'),
              info(c, 'أعلى وزن', '$bestW كجم'),
              info(c, 'أقصى وزن تقديري', '$e1rm كجم (لمرة واحدة)'),
              info(c, 'عدد المجموعات', '${hist.length} مجموعة')
            ]))
          ],
          h2(c, 'طريقة الأداء'),
          for (var i = 0; i < d.steps.length; i++)
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('${i + 1}. ${d.steps[i]}', style: TextStyle(color: c.tx, height: 1.5))),
          h2(c, 'الأخطاء الشائعة'),
          for (final m in d.mist) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $m', style: TextStyle(color: c.mu))),
          if (alts.isNotEmpty) ...[
            h2(c, 'البدائل لو الجهاز مش موجود'),
            chipsWrap([
              for (final x in alts)
                pill(c, '${x.n} (${eqName[x.eq]})', false, () {
                  Navigator.pop(c);
                  showEx(widget.parent, x);
                })
            ])
          ],
          gap(16),
          btn(c, 'أضف إلى جدول', () => addToRoutine(widget.parent, e), i: Icons.playlist_add),
          gap(8),
          row2(
              btn(c, 'فيديو الشرح', () => launchUrl(Uri.parse('https://www.youtube.com/results?search_query=${Uri.encodeComponent('${e.en} exercise form')}'), mode: LaunchMode.externalApplication),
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

  bool _inGroup(Ex e, String g) {
    if (g == 'الكل') return true;
    if (g == 'المفضلة') return isFav(e);
    if (g == 'مرونة') return e.cat == 'mob';
    if (g == 'ثبات') return e.cat == 'stab';
    if (g == 'فك') return e.cat == 'jaw';
    if (g == 'أوتار') return e.cat == 'tendon';
    if (g == 'وزن الجسم') return ['none', 'pullbar', 'dip'].contains(e.eq) && e.cat.isEmpty;
    return grpOf[e.pri] == g;
  }

  List<Widget> _lib(BuildContext c) {
    final L = searchEx(EXS, q.text).where((e) =>
        _inGroup(e, gf) &&
        (lvf == '0' || e.lv.toString() == lvf) &&
        (eqf == 'all' || (eqf == 'home' ? homeEq.contains(e.eq) : e.eq == eqf))).toList();
    final muscles = {for (final x in grpOf.entries) if (x.value == gf && x.key != 'full' && x.key != 'fullbody') x.key};
    void map() => Navigator.push(c, MaterialPageRoute(builder: (_) => const MusclePage()));
    return [
      field(c, q, 'ابحث بأي اسم للتمرين', on: (_) => setState(() {})),
      gap(4),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final g in groups)
              InkWell(
                  onTap: () => setState(() => gf = g),
                  child: Container(
                      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: g == gf ? kAc : Colors.transparent))),
                      child: Center(
                          widthFactor: 1,
                          child: Text(g, style: TextStyle(color: g == gf ? c.tx : c.mu, fontWeight: g == gf ? FontWeight.w700 : FontWeight.w500)))))
          ])),
      Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
          child: Row(children: [
            if (muscles.isNotEmpty) ...[BodyThumb(muscles, back: gf == 'ظهر' || gf == 'أسفل الظهر'), const SizedBox(width: 16)],
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(gf == 'الكل' ? 'كل التمارين' : gf, style: TextStyle(fontFamily: kHead, fontSize: 24, fontWeight: FontWeight.w700, color: c.tx)),
              Text('${L.length} تمرين من ${EXS.length}', style: TextStyle(color: c.mu, fontSize: 13.5))
            ])),
            TextButton(onPressed: map, child: Text('خريطة العضلات', style: TextStyle(color: c.ac, fontWeight: FontWeight.w700)))
          ])),
      gap(8),
      row2(drop(c, eqf, {'all': 'كل الأجهزة', 'home': 'منزلي', ...eqName}, (v) => setState(() => eqf = v)),
          drop(c, lvf, {'0': 'كل المستويات', '1': 'مبتدئ', '2': 'متوسط', '3': 'متقدم'}, (v) => setState(() => lvf = v))),
      gap(4),
      if (L.isEmpty) emptyState(c, Icons.search_off, 'مفيش تمرين بالشكل ده', 'غيّر كلمة البحث أو الفلاتر'),
      for (final e in L)
        InkWell(
            onTap: () => showEx(c, e),
            child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
                child: Row(children: [
                  ExThumb(e),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.n, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: c.tx)),
                    Text(e.en, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.mu)),
                    Text('${eqName[e.eq] ?? ''} • ${lvName[e.lv]}', style: TextStyle(fontSize: 13, color: c.mu))
                  ]))
                ])))
    ];
  }

  void _start(Map r, List d) {
    final rows = <String, dynamic>{};
    if (d.length > 3) {
      for (final x in (d[3] as List)) {
        if (x is Map) rows['${x['ex']}'] = {'reps': '${x['reps'] ?? ''}', 'w': '${x['w'] ?? ''}'};
      }
    }
    store.db['plan'] = {'t': '${r['n']} — ${d[0]}', 'ex': List<String>.from(d[1] as List), 'rows': rows};
    store.touch();
    store.go(0);
  }

  List<Widget> _rts(BuildContext c) {
    final mine = (store.db['routines'] as List);
    final all = <Map<String, dynamic>>[
      for (final p in presets) {'n': p.n, 'd': p.d, 'pre': true},
      for (final r in mine) Map<String, dynamic>.from(r as Map)
    ];
    return [
      btn(c, 'برامج التمرين: ابدأ تمرين مباشر', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const ProgramsPage())), i: Icons.play_circle_fill),
      gap(10),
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
              Expanded(child: Text('${d[0]}${(d as List).length > 2 && '${d[2]}'.isNotEmpty ? ' — ${d[2]}' : ''}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
              SizedBox(width: 110, child: btn(c, 'ابدأ اليوم', () => _start(all[ri], d), ghost: true))
            ]),
            gap(6),
            chipsWrap([
              for (final n in (d[1] as List).cast<String>())
                pill(c, n, false, () {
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
      s.c ??= EXS.where((e) => e.id < 104 && e.pri == s.m && e.lv <= level).toList();
      s.fb ??= EXS.where((e) => e.pri == s.m && e.lv <= level && e.cat.isEmpty && ['db', 'none', 'band', 'kb'].contains(e.eq)).toList();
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
        Text('هل عندك «${eqName[ask!.eq]}» في الجيم؟', textAlign: TextAlign.center, style: TextStyle(fontFamily: kHead, fontSize: 20, fontWeight: FontWeight.w800, color: c.tx)),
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

class _Row {
  final TextEditingController ex = TextEditingController(), reps = TextEditingController(), w = TextEditingController(), m = TextEditingController();
  bool ok = false;
}

class _Day {
  final TextEditingController n = TextEditingController(), part = TextEditingController();
  final List<_Row> rows = [_Row()];
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override
  State<EditorPage> createState() => _ES();
}

class _ES extends State<EditorPage> {
  final name = TextEditingController();
  final days = <_Day>[_Day()];

  void _pick(BuildContext c, _Row r) {
    final q = TextEditingController();
    showModalBottomSheet(
        context: c,
        isScrollControlled: true,
        backgroundColor: c.bg,
        builder: (ctx) => StatefulBuilder(builder: (ctx, st) {
              final L = searchEx(EXS, q.text).take(60).toList();
              return SizedBox(
                  height: MediaQuery.of(ctx).size.height * .8,
                  child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(children: [
                        field(ctx, q, 'ابحث عن تمرين...', on: (_) => st(() {})),
                        gap(8),
                        Expanded(
                            child: ListView(children: [
                          for (final e in L)
                            itemRow(ctx, e.n, '${e.en} • ${gName[e.pri]}', [eqName[e.eq] ?? ''], () {
                              setState(() {
                                r.ex.text = e.n;
                                r.m.text = gName[e.pri] ?? '';
                              });
                              Navigator.pop(ctx);
                            })
                        ]))
                      ])));
            }));
  }

  Widget _rowW(BuildContext c, _Day d, _Row r) {
    return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: r.ok ? const Color(0x1F3DD68C) : c.c2.withOpacity(.4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: r.ok ? const Color(0xFF3DD68C) : c.ln)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Column(children: [
            Row(children: [
              Expanded(flex: 3, child: field(c, r.ex, 'اسم التمرين', ro: r.ok)),
              if (!r.ok) IconButton(onPressed: () => _pick(c, r), icon: Icon(Icons.search, color: c.mu)),
              const SizedBox(width: 6),
              Expanded(flex: 2, child: field(c, r.reps, 'عدد التكرارات', ro: r.ok))
            ]),
            gap(8),
            Row(children: [
              Expanded(child: field(c, r.w, 'الوزن', nm: true, ro: r.ok)),
              const SizedBox(width: 8),
              Expanded(child: field(c, r.m, 'العضلة المستهدفة', ro: r.ok))
            ])
          ])),
          const SizedBox(width: 10),
          Column(children: [
            GestureDetector(
                onTap: () {
                  if (r.ex.text.trim().isEmpty) {
                    ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اكتب اسم التمرين الأول')));
                    return;
                  }
                  setState(() => r.ok = !r.ok);
                },
                child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: r.ok ? const Color(0xFF3DD68C) : Colors.transparent, borderRadius: BorderRadius.circular(8), border: Border.all(color: r.ok ? const Color(0xFF3DD68C) : c.mu, width: 2)),
                    child: r.ok ? const Icon(Icons.check, color: Colors.white) : null)),
            if (!r.ok && d.rows.length > 1)
              IconButton(onPressed: () => setState(() => d.rows.remove(r)), icon: Icon(Icons.delete_outline, color: c.mu))
          ])
        ]));
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
        appBar: AppBar(title: const Text('جدول جديد')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          field(c, name, 'اسم الجدول'),
          gap(12),
          for (final d in days)
            card(c, Column(children: [
              row2(field(c, d.n, 'اليوم'), field(c, d.part, 'الجزء المستهدف')),
              gap(12),
              for (final r in d.rows) _rowW(c, d, r),
              btn(c, '+ تمرين', () => setState(() => d.rows.add(_Row())), ghost: true, i: Icons.add)
            ])),
          Text('اضغط على المربع بجانب كل تمرين ليتحفظ ✓', style: TextStyle(color: c.mu, fontSize: 13)),
          gap(8),
          row2(btn(c, '+ يوم', () => setState(() => days.add(_Day())), ghost: true), btn(c, 'حفظ الجدول', () {
            final ds = <List<dynamic>>[];
            for (var i = 0; i < days.length; i++) {
              final rows = days[i].rows.where((r) => r.ok && r.ex.text.trim().isNotEmpty).toList();
              if (rows.isEmpty) continue;
              ds.add([
                days[i].n.text.trim().isEmpty ? 'يوم ${i + 1}' : days[i].n.text.trim(),
                [for (final r in rows) r.ex.text.trim()],
                days[i].part.text.trim(),
                [for (final r in rows) {'ex': r.ex.text.trim(), 'reps': r.reps.text.trim(), 'w': r.w.text.trim(), 'm': r.m.text.trim()}]
              ]);
            }
            if (name.text.trim().isEmpty || ds.isEmpty) {
              ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اكتب اسم الجدول وأكّد تمرين واحد على الأقل بالمربع ✓')));
              return;
            }
            (store.db['routines'] as List).add({'n': name.text.trim(), 'd': ds});
            store.touch();
            Navigator.pop(c);
          }))
        ]));
  }
}
