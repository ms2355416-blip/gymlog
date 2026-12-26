import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'store.dart';
import 'ui.dart';
import 'nut.dart';
import 'work.dart';
import 'tools.dart';
import 'dash.dart';
import 'onboarding.dart';
import 'scan.dart';
import 'foodsearch.dart' show toNum;
import 'strength.dart';
import 'kcal.dart';
import 'insights.dart';
import 'bulk.dart';
import 'program.dart';
import 'history2.dart';
import 'label.dart';
import 'learn.dart';

class Ring extends StatelessWidget {
  final double v, mx;
  final String l, u;
  final Color col;
  final bool redOver;
  final VoidCallback? onTap;
  const Ring(this.v, this.mx, this.l, this.u, {this.col = kAc, this.redOver = false, this.onTap, super.key});
  @override
  Widget build(BuildContext c) {
    final over = redOver && mx > 0 && v > mx;
    final cc = over ? kBad : col;
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(children: [
          AnimRing(
              v: v,
              mx: mx,
              col: cc,
              center: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: v),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (ctx, val, _) => Text('${val.round()}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: over ? kBad : c.tx)))),
          Text(l, style: TextStyle(fontWeight: FontWeight.w700, color: over ? kBad : c.tx)),
          Text('من ${mx.round()} $u', style: TextStyle(fontSize: 11, color: c.mu)),
          if (onTap != null) Text('تفاصيل', style: TextStyle(fontSize: 10.5, color: c.ac))
        ]));
  }
}

Widget _link(BuildContext c, IconData i, String t, VoidCallback f) => ListTile(
    dense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: Icon(i, color: c.mu, size: 22),
    title: Text(t, style: TextStyle(color: c.tx, fontSize: 15)),
    trailing: Icon(Icons.chevron_right, color: c.mu, size: 20),
    onTap: f);

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HS();
}

class _HS extends State<HomePage> {
  final ex = TextEditingController(), w = TextEditingController(), r = TextEditingController();
  String rs = '90';
  Timer? tm;
  DateTime end = DateTime.now();
  int left = 0;

  void sync() {
    if (ex.text != store.curEx) ex.text = store.curEx;
  }

  @override
  void initState() {
    super.initState();
    ex.text = store.curEx;
    store.addListener(sync);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (store.loadError) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 8), content: Text('ملف بياناتك القديم كان تالفًا. اتحفظت نسخة منه بدل ما تضيع (gymlog.v4.corrupt).')));
      }
      maybeShowOnboarding(context);
    });
  }

  @override
  void dispose() {
    store.removeListener(sync);
    tm?.cancel();
    super.dispose();
  }

  void startRest(int s) {
    tm?.cancel();
    end = DateTime.now().add(Duration(seconds: s));
    setState(() => left = s);
    tm = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final l = end.difference(DateTime.now()).inSeconds + 1;
      if (l <= 1 && DateTime.now().isAfter(end)) {
        tm?.cancel();
        HapticFeedback.vibrate();
        SystemSound.play(SystemSoundType.alert);
        if (mounted) setState(() => left = 0);
      } else if (mounted) {
        setState(() => left = l);
      }
    });
  }

  void repeatLast() {
    final ts = store.sets.where((s) => s['date'] == today()).toList();
    if (ts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('سجّل مجموعة الأول وبعدها كررها')));
      return;
    }
    final l = ts.last;
    if (DateTime.now().millisecondsSinceEpoch - num0(l['id']) < 2500) return; // منع التكرار بالضغط المزدوج
    store.sets.add({'id': DateTime.now().millisecondsSinceEpoch, 'date': today(), 'ex': l['ex'], 'w': l['w'], 'r': l['r']});
    store.curEx = '${l['ex']}';
    store.touch();
    HapticFeedback.lightImpact();
    final sec = int.parse(rs);
    if (sec > 0) startRest(sec);
  }

  String last() {
    final e = ex.text.trim();
    if (e.isEmpty) return '';
    final days = store.sets.where((s) => s['ex'] == e && (s['date'] as String).compareTo(today()) < 0).map((s) => s['date'] as String).toSet().toList()..sort();
    if (days.isEmpty) return '';
    final d = days.last;
    final line = 'آخر مرة ($d): ${store.sets.where((s) => s['ex'] == e && s['date'] == d).map((s) => '${s['w']}×${s['r']}').join('  ')}';
    final st = exStat(e);
    return st.any ? '$line\n${st.bestTxt}' : line;
  }

  String skipTxt(String e) {
    final n = num0((store.db['skips'] as Map)['${today()}|$e']).toInt();
    return n > 0 ? ' • متخطّاة $n' : '';
  }

  void skip() {
    final e = ex.text.trim();
    if (e.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر التمرين أولًا')));
      return;
    }
    final m = store.db['skips'] as Map;
    final k = '${today()}|$e';
    m[k] = num0(m[k]).toInt() + 1;
    store.touch();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتخطّيت مجموعة في $e')));
  }

  Future<void> editSet(BuildContext c, Map s) async {
    final wc = TextEditingController(text: '${s['w']}'), rc = TextEditingController(text: '${s['r']}');
    final ok = await showModalBottomSheet<bool>(
        context: c,
        isScrollControlled: true,
        backgroundColor: c.c1,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تعديل المجموعة — ${s['ex']}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ctx.tx)),
              gap(10),
              row2(field(ctx, wc, 'الوزن كجم', nm: true), field(ctx, rc, 'التكرارات', nm: true)),
              gap(10),
              btn(ctx, 'حفظ', () {
                final wv = toNum(wc.text), rv = toNum(rc.text);
                if (wv == null || rv == null || wv < 0 || wv > 1000 || rv < 1 || rv > 200) return;
                s['w'] = wv;
                s['r'] = rv.toInt();
                Navigator.pop(ctx, true);
              }, i: Icons.check)
            ])));
    if (ok == true) store.touch();
  }

  void pickName(String n) {
    store.curEx = n;
    ex.text = n;
    final plan = store.db['plan'] as Map?;
    final rows = plan == null ? null : plan['rows'];
    final row = rows is Map ? rows[n] : null;
    if (row is Map && '${row['w']}'.isNotEmpty) {
      w.text = '${row['w']}';
    } else {
      final prev = store.sets.where((s) => s['ex'] == n).toList();
      if (prev.isNotEmpty) w.text = '${prev.last['w']}';
    }
    if (row is Map && '${row['reps']}'.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty) {
      r.text = '${row['reps']}'.replaceAll(RegExp(r'[^0-9]'), '');
    }
    setState(() {});
  }

  void add() {
    void warn(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    final e = ex.text.trim(), wv = toNum(w.text), rv = toNum(r.text);
    if (e.isEmpty || wv == null || rv == null) return warn('اكتب التمرين والوزن والتكرارات');
    if (wv < 0 || wv > 1000) return warn('الوزن لازم يكون بين 0 و 1000 كجم');
    if (rv < 1 || rv > 200 || rv != rv.roundToDouble()) return warn('التكرارات لازم تكون رقم صحيح من 1 إلى 200');
    final reps = rv.toInt(), now = DateTime.now().millisecondsSinceEpoch;
    // منع التسجيل المزدوج: نفس المجموعة تمامًا خلال أقل من 2.5 ثانية
    if (store.sets.isNotEmpty) {
      final l = store.sets.last;
      if (l['ex'] == e && num0(l['w']) == wv && num0(l['r']) == reps && now - num0(l['id']) < 2500) return;
    }
    final before = exStat(e);
    final prevW = store.sets.where((s) => s['ex'] == e).map((s) => num0(s['w'])).toList();
    final isPr = wv > 0 && prevW.isNotEmpty && wv > prevW.reduce((a, b) => a > b ? a : b);
    final isE = before.any && e1rm(wv, reps) > before.bestE * 1.001;
    store.sets.add({'id': now, 'date': today(), 'ex': e, 'w': wv, 'r': reps});
    store.curEx = e;
    r.clear();
    store.touch();
    if (isPr) {
      warn('رقم قياسي جديد في $e: $wv كجم!');
    } else if (isE) {
      warn('أفضل أداء جديد في $e (تقدير 1RM أعلى)');
    }
    final s = int.parse(rs);
    if (s > 0) startRest(s);
  }

  @override
  Widget build(BuildContext c) {
    final t = today();
    final F = store.foods.where((x) => x['date'] == t).toList();
    double sm(String k) => F.fold(0.0, (a, x) => a + num0(x[k]));
    final g = store.goals, sk = store.streak();
    final plan = store.db['plan'] as Map?;
    final gr = <String, List>{};
    for (final s in store.sets.where((s) => s['date'] == t)) {
      (gr[s['ex'] as String] ??= []).add(s);
    }
    final remK = num0(g['kcal']) - sm('k');
    final macroTot = sm('p') * 4 + sm('c') * 4 + sm('f') * 9;
    final todaySets = store.sets.where((s) => s['date'] == t).toList();
    final todayVol = todaySets.fold(0.0, (a, s) => a + num0(s['w']) * num0(s['r']));
    final recents = <String>[];
    for (final s in store.sets.reversed) {
      final n = s['ex'] as String;
      if (!recents.contains(n)) recents.add(n);
      if (recents.length >= 6) break;
    }
    final md = store.muscleDays();
    final lastS = last();
    final wk0 = DateTime.now().subtract(Duration(days: DateTime.now().weekday % 7));
    final doneW = store.sets.where((s) => (s['date'] as String).compareTo(iso(wk0)) >= 0).map((s) => s['date']).toSet().length;
    final goalW = num0(store.db['weekGoal']).toInt().clamp(1, 7);
    final pool = EXS.where((e) => e.cat.isEmpty).toList();
    final ed = pool[(DateTime.now().millisecondsSinceEpoch ~/ 86400000) % pool.length];
    return ListView(padding: const EdgeInsets.all(14), children: [
      resumeBanner(c),
      Row(children: [
        Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF0D1117), Color(0xFF16222C)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kAc.withOpacity(.35))),
            child: const Center(child: DbIcon(size: 30))),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(greeting(), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.tx)),
          Text(arDay(DateTime.now()), style: TextStyle(fontSize: 12.5, color: c.mu))
        ])),
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.local_fire_department, color: kWarn, size: 20),
              const SizedBox(width: 4),
              Text('$sk', style: const TextStyle(color: kWarn, fontWeight: FontWeight.w800))
            ])),
        IconButton(onPressed: () => showSettings(c), icon: Icon(Icons.tune, color: c.mu))
      ]),
      gap(14),
      if (left > 0)
        Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Expanded(child: Text('راحة بين المجموعات', style: TextStyle(color: kInk, fontWeight: FontWeight.w700))),
              Text('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 20)),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => end = end.add(const Duration(seconds: 15))),
                  icon: const Icon(Icons.add_circle_outline, color: kInk)),
              TextButton(
                  onPressed: () {
                    tm?.cancel();
                    setState(() => left = 0);
                  },
                  child: const Text('تخطي', style: TextStyle(color: kInk)))
            ])),
      if (sk >= 3)
        Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kWarn.withOpacity(.14), borderRadius: BorderRadius.circular(14), border: Border.all(color: kWarn.withOpacity(.45))),
            child: Row(children: [
              const Icon(Icons.bolt, color: kWarn),
              const SizedBox(width: 8),
              Expanded(child: Text('$sk أيام تمرين متتالية — خد يوم راحة عشان عضلاتك تستشفي.', style: TextStyle(color: c.tx)))
            ])),
      Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: c.dk ? [const Color(0xFF14232F), const Color(0xFF151B23)] : [const Color(0xFFE6F6FD), Colors.white],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: kAc.withOpacity(.25))),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              Ring(sm('k'), num0(g['kcal']), 'سعرات', 'kcal', redOver: true, onTap: () => showMacroDetails(c, 'k')),
              Ring(sm('p'), num0(g['p']), 'بروتين', 'جم', col: kGood, onTap: () => showMacroDetails(c, 'p')),
              Ring(store.waterToday(), num0(g['w']), 'مياه', 'مل', col: const Color(0xFF4DA3FF))
            ]),
            gap(12),
            Text(remK >= 0 ? 'متبقي ${remK.round()} سعرة النهاردة' : 'زودت ${(-remK).round()} سعرة عن هدفك', style: TextStyle(fontWeight: FontWeight.w700, color: remK >= 0 ? c.tx : kBad)),
            if (num0(g['p']) - sm('p') > 0) Text('ولسه محتاج ${(num0(g['p']) - sm('p')).round()} جم بروتين', style: TextStyle(fontSize: 12.5, color: c.mu)),
            GestureDetector(
                onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const GoalCalcPage())),
                child: Padding(padding: const EdgeInsets.only(top: 6), child: Text('احسب احتياجك من السعرات والبروتين ›', style: TextStyle(fontSize: 12.5, color: c.ac, fontWeight: FontWeight.w700)))),
            if (macroTot > 0) ...[
              gap(8),
              ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                      height: 8,
                      child: Row(children: [
                        Expanded(flex: (sm('p') * 4 * 100 / macroTot).round().clamp(1, 100).toInt(), child: Container(color: kGood)),
                        Expanded(flex: (sm('c') * 4 * 100 / macroTot).round().clamp(1, 100).toInt(), child: Container(color: kAc)),
                        Expanded(flex: (sm('f') * 9 * 100 / macroTot).round().clamp(1, 100).toInt(), child: Container(color: kWarn))
                      ]))),
              gap(6),
              Text('بروتين ${(sm('p') * 4 * 100 / macroTot).round()}% • كارب ${(sm('c') * 4 * 100 / macroTot).round()}% • دهون ${(sm('f') * 9 * 100 / macroTot).round()}%', style: TextStyle(fontSize: 12, color: c.mu))
            ]
          ])),
      dashExtra(c, foods: F, goals: g),
      gap(8),
      row2(btn(c, 'ابدأ تمرين', () => store.go(1), i: Icons.play_arrow), btn(c, 'أضف وجبة', () => store.go(2, n: 1), ghost: true, i: Icons.add)),
      weeklyReportCard(c),
      heatmapCard(c),
      Row(children: [
        Expanded(child: statBox(c, '${todaySets.length}', 'مجموعات النهاردة')),
        const SizedBox(width: 8),
        Expanded(child: statBox(c, '${todayVol.round()}', 'حجم التمرين كجم')),
        const SizedBox(width: 8),
        Expanded(child: statBox(c, '${gr.length}', 'تمارين النهاردة'))
      ]),
      gap(12),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('هدف الأسبوع: $doneW من $goalW تمرين', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
          IconButton(
              onPressed: () {
                store.db['weekGoal'] = (goalW - 1).clamp(1, 7);
                store.touch();
              },
              icon: Icon(Icons.remove_circle_outline, color: c.mu)),
          IconButton(
              onPressed: () {
                store.db['weekGoal'] = (goalW + 1).clamp(1, 7);
                store.touch();
              },
              icon: const Icon(Icons.add_circle_outline, color: kAc))
        ]),
        progBar(c, '', doneW.toDouble(), goalW.toDouble(), 'تمرين')
      ])),
      if (store.sets.isNotEmpty)
        card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('جاهزية العضلات', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          gap(8),
          chipsWrap([
            for (final m in const ['chest', 'back', 'shoulders', 'biceps', 'triceps', 'quads', 'hams', 'glutes', 'abs', 'calves'])
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(14)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: md[m] == null ? c.mu : md[m]! <= 1 ? kBad : md[m]! == 2 ? kWarn : kGood)),
                    const SizedBox(width: 6),
                    Text('${gName[m]}', style: TextStyle(fontSize: 12.5, color: c.tx))
                  ]))
          ]),
          gap(6),
          Text('أحمر: لسه بتتعافى • أصفر: قربت • أخضر: جاهزة • رمادي: ما اتدرّبتش', style: TextStyle(fontSize: 11.5, color: c.mu))
        ])),
      GestureDetector(
          onTap: () => showEx(context, ed),
          child: card(c, Row(children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.lightbulb_outline, color: kAc)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تمرين اليوم المقترح', style: TextStyle(color: c.mu, fontSize: 12)),
              Text(ed.n, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
              Text('${ed.en} • ${gName[ed.pri]}', style: TextStyle(color: c.mu, fontSize: 12))
            ])),
            Icon(Icons.chevron_left, color: c.mu)
          ]))),
      if (plan != null)
        card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${plan['t']}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
            IconButton(
                onPressed: () {
                  store.db['plan'] = null;
                  store.touch();
                },
                icon: Icon(Icons.close, color: c.mu))
          ]),
          chipsWrap([
            for (final n in (plan['ex'] as List).cast<String>())
              pill(c, n, gr.containsKey(n), () => pickName(n))
          ])
        ])),
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('سجّل مجموعة', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        if (recents.isNotEmpty && ex.text.trim().isEmpty) ...[
          Text('آخر تمارينك', style: TextStyle(color: c.mu, fontSize: 12)),
          gap(4),
          chipsWrap([for (final n in recents) pill(c, n, false, () => pickName(n))]),
          gap(8)
        ],
        field(c, ex, 'اسم التمرين', on: (v) {
          store.curEx = v;
          setState(() {});
        }),
        if (ex.text.trim().isNotEmpty && !BY.containsKey(ex.text.trim()))
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: chipsWrap([
                for (final n in EXS.map((e) => e.n).where((n) => n.contains(ex.text.trim())).take(5))
                  pill(c, n, false, () {
                    ex.text = n;
                    store.curEx = n;
                    setState(() {});
                  })
              ])),
        if (lastS.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(lastS, style: TextStyle(color: c.mu, fontSize: 13))),
        gap(8),
        row2(field(c, w, 'الوزن كجم (0 لوزن الجسم)', nm: true), field(c, r, 'التكرارات', nm: true)),
        gap(8),
        row2(drop(c, rs, {'60': 'راحة 60 ث', '90': 'راحة 90 ث', '120': 'راحة 2 د', '180': 'راحة 3 د', '0': 'بدون مؤقت'}, (v) => setState(() => rs = v)),
            btn(c, 'سجّل', add, i: Icons.check)),
        gap(8),
        row2(btn(c, 'تخطي المجموعة', skip, ghost: true, i: Icons.skip_next), todaySets.isNotEmpty ? btn(c, 'كرر آخر مجموعة', repeatLast, ghost: true, i: Icons.replay) : const SizedBox.shrink())
      ])),
      for (final k in gr.keys)
        card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$k${skipTxt(k)}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          for (var i = 0; i < gr[k]!.length; i++)
            Row(children: [
              Expanded(child: GestureDetector(onTap: () => editSet(c, gr[k]![i]), behavior: HitTestBehavior.opaque, child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('مجموعة ${i + 1}: ${gr[k]![i]['w']} كجم × ${gr[k]![i]['r']}  ✎', style: TextStyle(color: c.tx))))),
              IconButton(
                  onPressed: () {
                    final st = gr[k]![i];
                    final at = store.sets.indexOf(st);
                    store.sets.remove(st);
                    store.touch();
                    ScaffoldMessenger.of(c).showSnackBar(SnackBar(
                        content: const Text('اتحذفت المجموعة'),
                        action: SnackBarAction(
                            label: 'تراجع',
                            onPressed: () {
                              store.sets.insert(at < 0 || at > store.sets.length ? store.sets.length : at, st);
                              store.touch();
                            })));
                  },
                  icon: Icon(Icons.delete_outline, color: c.mu))
            ])
        ])),
      ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 4),
          shape: const Border(),
          title: Text('كل الأدوات', style: TextStyle(color: c.tx, fontWeight: FontWeight.w700)),
          children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 4), child: Text('التمرين', style: TextStyle(color: c.tx, fontSize: 17, fontWeight: FontWeight.w700))),
      _link(c, Icons.list_alt, 'جدولي', () => store.go(1, w: 1)),
      _link(c, Icons.fitness_center, 'برامج التمرين', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const ProgramsPage()))),
      _link(c, Icons.history, 'سجل التمارين', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const HistoryPage()))),
      _link(c, Icons.history_toggle_off, 'سجل الجلسات', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const SessionsPage()))),
      _link(c, Icons.accessibility_new, 'تاريخ العضلات', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const MuscleHistoryPage()))),
      Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 4), child: Text('الأكل', style: TextStyle(color: c.tx, fontSize: 17, fontWeight: FontWeight.w700))),
      _link(c, Icons.restaurant, 'أضف وجبة', () => store.go(2, n: 1)),
      _link(c, Icons.qr_code_scanner, 'مسح باركود', () => Navigator.push(c, MaterialPageRoute(builder: (_) => ScanPage(c)))),
      _link(c, Icons.document_scanner_outlined, 'قراءة ملصق غذائي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const LabelPage()))),
      _link(c, Icons.playlist_add, 'أطعمة بالجملة', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const BulkAddPage()))),
      _link(c, Icons.local_fire_department_outlined, 'تفاصيل السعرات', () => showMacroDetails(c, 'k')),
      _link(c, Icons.water_drop_outlined, 'أضف كوب مياه', () => store.water(250)),
      Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 4), child: Text('المزيد', style: TextStyle(color: c.tx, fontSize: 17, fontWeight: FontWeight.w700))),
      _link(c, Icons.monitor_weight_outlined, 'سجّل وزنك', () async {
            final last = store.db['body'] as List;
            final v = await askNum(c, 'وزنك اليوم (كجم)', 'مثال: 72.5', init: last.isEmpty ? null : num0(last.last['kg']));
            if (v == null) return;
            if (v < 20 || v > 400) {
              if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('الوزن لازم يكون بين 20 و 400 كجم')));
              return;
            }
            store.logWeight(v);
            HapticFeedback.lightImpact();
          }),
      _link(c, Icons.flag_outlined, 'احسب احتياجي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const GoalCalcPage()))),
      _link(c, Icons.calculate_outlined, 'أدوات وحاسبات', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const ToolsPage()))),
      _link(c, Icons.emoji_events_outlined, 'إنجازاتي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const AchievementsPage()))),
      _link(c, Icons.menu_book, 'المعرفة والأمان', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const KnowledgePage()))),
          ])
    ]);
  }
}
