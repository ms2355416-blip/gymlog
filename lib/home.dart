import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'profile.dart' show restPref;
import 'search.dart';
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
import 'thumb.dart';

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

Widget _link(BuildContext c, String t, VoidCallback f) => InkWell(
    onTap: f,
    child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
        child: Row(children: [
          Expanded(child: Text(t, style: TextStyle(color: c.tx, fontSize: 16, fontWeight: FontWeight.w600))),
          Icon(Icons.chevron_right, color: c.mu, size: 20)
        ])));

Widget _title(BuildContext c, String t, {String side = ''}) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 6),
    child: Row(children: [
      Expanded(child: Text(t, style: TextStyle(fontFamily: kHead, color: c.tx, fontSize: 18, fontWeight: FontWeight.w700))),
      if (side.isNotEmpty) Text(side, style: TextStyle(color: c.mu, fontSize: 14))
    ]));

/// زر مسطح: ممتلئ (fill) أو بحدود.
Widget _act(BuildContext c, String t, VoidCallback f, {Color? fill, Color? ink}) => Material(
    color: fill ?? Colors.transparent,
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4), side: fill == null ? BorderSide(color: c.dk ? const Color(0xFF55555F) : c.ln) : BorderSide.none),
    child: InkWell(
        onTap: f,
        child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: ink ?? c.tx)))));

Widget _big(String t, Color col, double size) => FittedBox(
    fit: BoxFit.scaleDown, child: Text(t, style: TextStyle(fontFamily: kHead, fontSize: size, height: 1.25, fontWeight: FontWeight.w700, color: col)));

/// ملخص اليوم: سعرات، بروتين، مياه، كارب ودهون. كل الأرقام من المسجل فعلًا.
List<Widget> _today(BuildContext c, double Function(String) sm, Map g) {
  final left = num0(g['kcal']) - sm('k'), water = store.waterToday();
  Widget macro(String name, String k, Color col) => Expanded(
      child: InkWell(
          onTap: () => showMacroDetails(c, k),
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '$name ', style: TextStyle(color: col, fontWeight: FontWeight.w700)),
                TextSpan(text: '${sm(k).round()}', style: TextStyle(color: c.tx, fontWeight: FontWeight.w700)),
                TextSpan(text: ' / ${num0(g[k]).round()} جم', style: TextStyle(color: c.mu)),
              ]), style: const TextStyle(fontSize: 14)))));
  return [
    Material(
        color: c.calBg,
        child: InkWell(
            onTap: () => showMacroDetails(c, 'k'),
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(left >= 0 ? 'سعرة متبقية' : 'سعرة فوق هدفك', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.tx)),
                    Text('أكلت ${sm('k').round()} من ${num0(g['kcal']).round()}', style: TextStyle(fontSize: 14, color: c.mu))
                  ])),
                  _big('${left.abs().round()}', left < 0 ? kBad : c.calFg, 40)
                ])))),
    IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
          flex: 10,
          child: Material(
              color: c.proBg,
              child: InkWell(
                  onTap: () => showMacroDetails(c, 'p'),
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('بروتين', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.tx)),
                        _big('${sm('p').round()}', sm('p') > num0(g['p']) ? kBad : c.proFg, 30),
                        Text('من ${num0(g['p']).round()} جم', style: TextStyle(fontSize: 13, color: c.mu))
                      ]))))),
      Expanded(
          flex: 11,
          child: Container(
              color: c.watBg,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('مياه', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.tx)),
                  _big('${water.round()}', c.watFg, 30),
                  Text('من ${num0(g['w']).round()} مل', style: TextStyle(fontSize: 13, color: c.mu))
                ])),
                SizedBox(
                    width: 60,
                    child: Semantics(label: 'أضف 250 مل مياه', button: true, child: Center(child: _act(c, '250+', () => store.water(250), fill: c.c2))))
              ]))),
    ])),
    Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
        child: Row(children: [
          macro('كارب', 'c', c.carbFg),
          macro('دهون', 'f', c.tx),
          TextButton(
              onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const GoalCalcPage())),
              child: Text('تعديل هدفي', style: TextStyle(color: c.ac, fontSize: 13)))
        ])),
  ];
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HS();
}

class _HS extends State<HomePage> {
  final ex = TextEditingController(), w = TextEditingController(), r = TextEditingController();
  String rs = '$restPref';
  int _restPref = restPref;
  Timer? tm;
  DateTime end = DateTime.now();
  int left = 0;

  void sync() {
    // لو الراحة الافتراضية اتغيرت من الإعدادات
    if (_restPref != restPref) {
      _restPref = restPref;
      rs = '$_restPref';
      if (mounted) setState(() {});
    }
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

  final logKey = GlobalKey();

  void toLog() {
    final x = logKey.currentContext;
    if (x != null) Scrollable.ensureVisible(x, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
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
    final typed = ex.text.trim(), e = exByName(typed)?.n ?? typed, wv = toNum(w.text), rv = toNum(r.text);
    if (e != typed) {
      ex.text = e;
      store.curEx = e;
    }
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
    final now = DateTime.now();
    final wk0 = DateTime(now.year, now.month, now.day - (now.weekday % 7));
    final trained = store.sets.map((s) => s['date'] as String).toSet();
    final doneW = trained.where((d) => d.compareTo(iso(wk0)) >= 0).length;
    final goalW = num0(store.db['weekGoal']).toInt().clamp(1, 7);
    final pool = EXS.where((e) => e.cat.isEmpty).toList();
    final ed = pool[(DateTime.now().millisecondsSinceEpoch ~/ 86400000) % pool.length];
    const days = ['أحد', 'اثنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت'];

    Widget side(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w);

    return SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      side(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        resumeBanner(c),
        Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.tx, width: 2))),
            child: Row(children: [
              Image.asset('assets/logo.png', width: 32),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(greeting(), style: TextStyle(fontFamily: kHead, fontSize: 20, fontWeight: FontWeight.w700, color: c.tx)),
                Text(arDay(DateTime.now()), style: TextStyle(fontSize: 13, color: c.mu))
              ])),
              Text('سلسلة $sk', style: TextStyle(color: c.calFg, fontSize: 14, fontWeight: FontWeight.w700)),
              IconButton(tooltip: 'الإعدادات', onPressed: () => showSettings(c), icon: Icon(Icons.tune, color: c.tx))
            ])),
        if (left > 0)
          Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(4)),
              child: Row(children: [
                const Expanded(child: Text('راحة بين المجموعات', style: TextStyle(color: kInk, fontWeight: FontWeight.w700))),
                Text('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: kInk, fontWeight: FontWeight.w700, fontSize: 20)),
                IconButton(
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
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('$sk أيام تمرين متتالية — خد يوم راحة عشان عضلاتك تستشفي.', style: TextStyle(color: c.calFg, fontSize: 14))),
        gap(10),
        Text('تمرين النهاردة', style: TextStyle(fontFamily: kHead, fontSize: 21, fontWeight: FontWeight.w700, color: c.tx)),
        Text(todaySets.isEmpty ? 'لسه ما سجلتش أي مجموعة.' : '${todaySets.length} مجموعة • ${gr.length} تمرين • حجم ${todayVol.round()} كجم',
            style: TextStyle(fontSize: 14.5, color: c.mu)),
        gap(8),
        Row(children: [
          Expanded(flex: 3, child: _act(c, 'ابدأ تمرين', () => store.go(1), fill: kAc, ink: kInk)),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: _act(c, 'سجّل مجموعة', toLog))
        ]),
        if (plan != null) ...[
          gap(8),
          Row(children: [
            Expanded(child: Text('${plan['t']}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
            IconButton(
                tooltip: 'إلغاء الجدول',
                onPressed: () {
                  store.db['plan'] = null;
                  store.touch();
                },
                icon: Icon(Icons.close, color: c.mu))
          ]),
          chipsWrap([
            for (final n in (plan['ex'] as List).cast<String>())
              pill(c, n, gr.containsKey(n), () {
                pickName(n);
                toLog();
              })
          ])
        ],
        gap(12),
      ])),
      ..._today(c, sm, g),
      side(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        gap(12),
        Row(children: [
          Expanded(flex: 3, child: _act(c, 'أضف وجبة', () => store.go(2, n: 1), fill: c.tx, ink: c.bg)),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: _act(c, 'مسح باركود', () => Navigator.push(c, MaterialPageRoute(builder: (_) => ScanPage(c)))))
        ]),
        _title(c, 'الأسبوع', side: '$doneW من $goalW تمارين'),
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
                child: Builder(builder: (_) {
              final d = DateTime(wk0.year, wk0.month, wk0.day + i);
              final isToday = iso(d) == t, done = trained.contains(iso(d));
              return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 4, color: done ? c.proFg : isToday ? kAc : c.ln))),
                  child: Column(children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Text(days[i], style: TextStyle(fontSize: 13, color: isToday ? c.tx : c.mu))),
                    Text('${d.day}', style: TextStyle(fontSize: 13, color: isToday ? c.tx : c.mu, fontWeight: isToday ? FontWeight.w700 : FontWeight.w400))
                  ]));
            }))
        ]),
        gap(6),
        _link(c, 'جدولي وبرامج التمرين', () => store.go(1, w: 1)),
        _link(c, 'سجل التمارين', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const HistoryPage()))),

        // ---------- تسجيل مجموعة
        KeyedSubtree(key: logKey, child: _title(c, 'سجّل مجموعة')),
        if (recents.isNotEmpty && ex.text.trim().isEmpty) ...[
          Text('آخر تمارينك', style: TextStyle(color: c.mu, fontSize: 13)),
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
                for (final n in searchEx(EXS, ex.text).take(5).map((e) => e.n))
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
        row2(btn(c, 'تخطي المجموعة', skip, ghost: true), todaySets.isNotEmpty ? btn(c, 'كرر آخر مجموعة', repeatLast, ghost: true) : const SizedBox.shrink()),
        for (final k in gr.keys) ...[
          gap(12),
          Text('$k${skipTxt(k)}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          for (var i = 0; i < gr[k]!.length; i++)
            Container(
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
                child: Row(children: [
                  Expanded(
                      child: GestureDetector(
                          onTap: () => editSet(c, gr[k]![i]),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text('مجموعة ${i + 1}: ${gr[k]![i]['w']} كجم × ${gr[k]![i]['r']}  ✎', style: TextStyle(color: c.tx))))),
                  IconButton(
                      tooltip: 'حذف المجموعة',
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
                ]))
        ],
        gap(22),

        // ---------- متابعة اليوم والأسبوع
        dashExtra(c, foods: F, goals: g),
        weeklyReportCard(c),
        heatmapCard(c),
        _title(c, 'هدف الأسبوع'),
        Row(children: [
          Expanded(child: Text('$doneW من $goalW تمرين', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
          IconButton(
              tooltip: 'قلل الهدف',
              onPressed: () {
                store.db['weekGoal'] = (goalW - 1).clamp(1, 7);
                store.touch();
              },
              icon: Icon(Icons.remove_circle_outline, color: c.mu)),
          IconButton(
              tooltip: 'زوّد الهدف',
              onPressed: () {
                store.db['weekGoal'] = (goalW + 1).clamp(1, 7);
                store.touch();
              },
              icon: Icon(Icons.add_circle_outline, color: c.ac))
        ]),
        LinearProgressIndicator(value: (doneW / goalW).clamp(0.0, 1.0).toDouble(), minHeight: 6, color: c.proFg, backgroundColor: c.c2),
        if (store.sets.isNotEmpty) ...[
          _title(c, 'جاهزية العضلات'),
          chipsWrap([
            for (final m in const ['chest', 'back', 'shoulders', 'biceps', 'triceps', 'quads', 'hams', 'glutes', 'abs', 'calves'])
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(4)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: md[m] == null ? c.mu : md[m]! <= 1 ? kBad : md[m]! == 2 ? kWarn : kGood)),
                    const SizedBox(width: 6),
                    Text('${gName[m]}', style: TextStyle(fontSize: 13, color: c.tx))
                  ]))
          ]),
          gap(6),
          Text('أحمر: لسه بتتعافى • أصفر: قربت • أخضر: جاهزة • رمادي: ما اتدرّبتش', style: TextStyle(fontSize: 12.5, color: c.mu))
        ],
        _title(c, 'تمرين اليوم المقترح'),
        InkWell(
            onTap: () => showEx(context, ed),
            child: Row(children: [
              ExThumb(ed),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ed.n, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                Text('${ed.en} • ${gName[ed.pri]}', style: TextStyle(color: c.mu, fontSize: 13))
              ]))
            ])),
        gap(14),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Text('كل الأدوات', style: TextStyle(color: c.tx, fontWeight: FontWeight.w700)),
          children: [
      _title(c, 'التمرين'),
      _link(c, 'برامج التمرين', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const ProgramsPage()))),
      _link(c, 'سجل الجلسات', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const SessionsPage()))),
      _link(c, 'تاريخ العضلات', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const MuscleHistoryPage()))),
      _title(c, 'الأكل'),
      _link(c, 'قراءة ملصق غذائي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const LabelPage()))),
      _link(c, 'أطعمة بالجملة', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const BulkAddPage()))),
      _link(c, 'تفاصيل السعرات', () => showMacroDetails(c, 'k')),
      _title(c, 'المزيد'),
      _link(c, 'سجّل وزنك', () async {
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
      _link(c, 'تعديل هدفي واحتياجي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const GoalCalcPage()))),
      _link(c, 'أدوات وحاسبات', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const ToolsPage()))),
      _link(c, 'إنجازاتي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const AchievementsPage()))),
      _link(c, 'المعرفة والأمان', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const KnowledgePage()))),
          ]),
        gap(16),
      ])),
    ]));
  }
}
