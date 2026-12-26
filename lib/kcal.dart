import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'foodsearch.dart';
import 'nut.dart';
import 'store.dart';
import 'ui.dart';

/// اقتراح أطعمة تكمّل المتبقي من السعرات/البروتين. كل القيم من قاعدة الأطعمة (لكل 100 جم)،
/// والكمية المقترحة تقدير حصة معقولة مش وصفة طبية.
class Sug {
  final Map<String, dynamic> f;
  final double g;
  Sug(this.f, this.g);
  double get k => num0(f['k']) * g / 100;
  double get p => num0(f['p']) * g / 100;
}

const _skipCats = {'مشروبات', 'صلصات وتوابل', 'مكملات', 'Open Food Facts'};

List<Sug> suggestFill({required double remK, required double remP, int n = 6}) {
  // لو السعرات خلصت لكن البروتين ناقص: اقترح أخف الخيارات
  final budget = remK > 60 ? remK : (remP > 5 ? 200.0 : 0.0);
  if (budget <= 0) return [];
  final cap = budget < 450 ? budget : 450.0;
  // تكرار أكلك: الأطعمة اللي بتسجلها كتير ليها أفضلية
  final freq = <String, int>{};
  for (final x in store.foods.reversed.take(300)) {
    final k = normAr('${x['n']}');
    freq[k] = (freq[k] ?? 0) + 1;
  }
  final out = <MapEntry<double, Sug>>[];
  for (final f in FOODS) {
    if (_skipCats.contains(f['cat'])) continue;
    final k100 = num0(f['k']), p100 = num0(f['p']);
    if (k100 <= 0) continue;
    // أكبر حصة من الخيارات دي تدخل في الحد
    double? g;
    for (final opt in const [200.0, 150.0, 100.0, 50.0, 30.0]) {
      if (k100 * opt / 100 <= cap) {
        g = opt;
        break;
      }
    }
    if (g == null) continue;
    final s = Sug(f, g);
    double score;
    if (remP > 5) {
      score = (s.p < remP ? s.p : remP) * 3 - s.k * 0.02;
      // كثافة البروتين (جم لكل 100 سعرة) تفرق بين الخفيف والتقيل
      score += (p100 / k100) * 20;
    } else {
      score = -(budget - s.k).abs() * 0.05 + s.p * 0.5;
    }
    score += (freq[normAr('${f['n']}')] ?? 0).clamp(0, 5) * 2.0;
    out.add(MapEntry(score, s));
  }
  out.sort((a, b) => b.key.compareTo(a.key));
  final res = <Sug>[];
  final perCat = <String, int>{};
  for (final e in out) {
    final cat = '${e.value.f['cat']}';
    if ((perCat[cat] ?? 0) >= 2) continue;
    perCat[cat] = (perCat[cat] ?? 0) + 1;
    res.add(e.value);
    if (res.length >= n) break;
  }
  return res;
}

String _f0(double v) => v.round().toString();

String timeOf(dynamic id) {
  final v = num0(id);
  if (v < 1e12) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(v.toInt());
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

double _sumOn(String date, String key) => store.foods.where((x) => x['date'] == date).fold(0.0, (a, x) => a + num0(x[key]));

/// تفاصيل السعرات (k) أو البروتين (p) أو الكارب (c) أو الدهون (f) لليوم.
void showMacroDetails(BuildContext c, String key) {
  showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => ListenableBuilder(listenable: store, builder: (ctx2, _) => _MacroSheet(key, host: c)));
}

class _MacroSheet extends StatelessWidget {
  final String mk;
  final BuildContext host;
  const _MacroSheet(this.mk, {required this.host});

  @override
  Widget build(BuildContext c) {
    final isK = mk == 'k';
    final unit = isK ? 'سعرة' : 'جم';
    final name = const {'k': 'سعرات', 'p': 'بروتين', 'c': 'كارب', 'f': 'دهون'}[mk]!;
    final title = isK ? 'تفاصيل السعرات' : 'تفاصيل ${const {'p': 'البروتين', 'c': 'الكارب', 'f': 'الدهون'}[mk]}';
    final goal = num0(store.goals[isK ? 'kcal' : mk]);
    final tone = {'k': kAc, 'p': kGood, 'c': c.carbFg, 'f': kWarn}[mk]!;
    final t = today();
    final F = store.foods.where((x) => x['date'] == t).toList()..sort((a, b) => num0(a['id']).compareTo(num0(b['id'])));
    final tot = F.fold(0.0, (a, x) => a + num0(x[mk]));
    final over = isK && goal > 0 && tot > goal;
    final col = over ? kBad : tone;
    final remK = num0(store.goals['kcal']) - _sumOn(t, 'k');
    final remP = num0(store.goals['p']) - _sumOn(t, 'p');
    final remC = num0(store.goals['c']) - _sumOn(t, 'c');
    final remF = num0(store.goals['f']) - _sumOn(t, 'f');
    final sug = suggestFill(remK: remK, remP: remP);
    final nearLimit = isK && !over && goal > 0 && tot >= goal * .9;

    return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .88,
        minChildSize: .5,
        maxChildSize: .95,
        builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 10, 16, 30), children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.ln, borderRadius: BorderRadius.circular(2)))),
              gap(12),
              Row(children: [
                Expanded(child: Text(title, style: TextStyle(fontFamily: kHead, fontSize: 20, fontWeight: FontWeight.w800, color: c.tx))),
                IconButton(onPressed: () => Navigator.pop(c), icon: Icon(Icons.close, color: c.mu))
              ]),
              // الرقم الكبير
              Center(
                  child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: tot),
                      duration: const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => Text('${v.round()}', style: TextStyle(fontFamily: kHead, fontSize: 46, fontWeight: FontWeight.w900, color: col)))),
              Center(child: Text('من ${_f0(goal)} $unit', style: TextStyle(color: c.mu))),
              gap(10),
              progBar(c, '', tot, goal, unit, col: col),
              if (over)
                _banner(c, Icons.warning_amber_rounded, kBad, 'تخطيت هدفك بـ ${_f0(tot - goal)} سعرة. مفيش مشكلة تكمّل يومك، بس خلّي وجباتك الجاية أخف.'),
              if (nearLimit) _banner(c, Icons.info_outline, kWarn, 'قربت من حدك: فاضل ${_f0(goal - tot)} سعرة بس.'),
              if (!over && goal > 0 && tot < goal) ...[
                gap(4),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _chip(c, 'باقي سعرات', remK > 0 ? _f0(remK) : '0', kAc),
                  _chip(c, 'باقي بروتين', remP > 0 ? '${_f0(remP)} جم' : 'خلص ✓', kGood),
                  _chip(c, 'باقي كارب', remC > 0 ? '${_f0(remC)} جم' : 'خلص ✓', kAc),
                  _chip(c, 'باقي دهون', remF > 0 ? '${_f0(remF)} جم' : 'خلص ✓', kWarn),
                ])
              ],
              h2(c, 'آخر 7 أيام'),
              _week(c, mk, goal, isK, tone),
              h2(c, 'اللي سجلته النهاردة'),
              if (F.isEmpty) emptyState(c, Icons.restaurant_menu, 'مفيش أكل متسجل', 'سجّل وجبة وهتظهر هنا بوقتها.', action: 'أضف وجبة', onTap: () {
                    Navigator.pop(c);
                    store.go(2, n: 1);
                  }),
              for (final m in meals)
                if (F.any((x) => x['meal'] == m)) ...[
                  Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Row(children: [
                        Expanded(child: Text(m, style: TextStyle(fontWeight: FontWeight.w800, color: c.ac))),
                        Text('${_f0(F.where((x) => x['meal'] == m).fold(0.0, (a, x) => a + num0(x[mk])))} $unit', style: TextStyle(color: c.mu, fontWeight: FontWeight.w700))
                      ])),
                  for (final x in F.where((x) => x['meal'] == m)) _entry(c, x, mk, unit),
                ],
              if (F.isNotEmpty) ...[
                gap(10),
                // أكتر أصناف ساهمت
                Builder(builder: (_) {
                  final s = [...F]..sort((a, b) => num0(b[mk]).compareTo(num0(a[mk])));
                  final top = s.first;
                  final share = tot <= 0 ? 0 : (num0(top[mk]) / tot * 100).round();
                  return Text('أكتر صنف ساهم: ${top['n']} ($share% من $name اليوم)', style: TextStyle(color: c.mu, fontSize: 12.5));
                })
              ],
              h2(c, over ? 'خيارات خفيفة' : 'اقتراحات تكمّل بيها يومك'),
              if (sug.isEmpty)
                Text(over || remK <= 0 ? 'وصلت لهدفك أو عدّيته، فمفيش اقتراحات إضافة النهاردة.' : 'مفيش اقتراح مناسب للمتبقي دلوقتي.', style: TextStyle(color: c.mu))
              else ...[
                Text(remP > 5 ? 'باقي لك ${_f0(remP)} جم بروتين' : 'على قد باقي سعراتك', style: TextStyle(color: c.mu, fontSize: 12.5)),
                gap(6),
                for (final s in sug)
                  GestureDetector(
                      onTap: () => showFood(host, {...s.f, 'g0': s.g.round()}),
                      child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
                          child: Row(children: [
                            Container(width: 38, height: 38, decoration: BoxDecoration(color: kAc.withOpacity(.12), shape: BoxShape.circle), child: Icon(Icons.add, color: c.ac)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${s.f['n']}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                              Text('${s.g.round()} جم • ${_f0(s.k)} kcal • بروتين ${_f0(s.p)} جم', style: TextStyle(color: c.mu, fontSize: 12.5))
                            ])),
                            Icon(Icons.chevron_left, color: c.mu)
                          ])))
              ],
              gap(8),
              btn(c, 'احسب احتياجك من السعرات والبروتين', () {
                Navigator.pop(c);
                Navigator.push(host, MaterialPageRoute(builder: (_) => const GoalCalcPage()));
              }, ghost: true, i: Icons.calculate)
            ]));
  }

  Widget _banner(BuildContext c, IconData i, Color col, String t) => Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: col.withOpacity(.13), borderRadius: BorderRadius.circular(14), border: Border.all(color: col.withOpacity(.5))),
      child: Row(children: [Icon(i, color: col), const SizedBox(width: 8), Expanded(child: Text(t, style: TextStyle(color: c.tx, height: 1.5)))]));

  Widget _chip(BuildContext c, String l, String v, Color col) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: col.withOpacity(.12), borderRadius: BorderRadius.circular(14)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(v, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
        Text(l, style: TextStyle(fontSize: 11.5, color: c.mu))
      ]));

  Widget _week(BuildContext c, String key, double goal, bool isK, Color tone) {
    const lbl = ['إ', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day).subtract(Duration(days: i))];
    final vals = [for (final d in days) _sumOn(iso(d), key)];
    var mx = goal * 1.25;
    for (final v in vals) {
      if (v > mx) mx = v;
    }
    if (mx <= 0) mx = 1;
    return SizedBox(
        height: 110,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++)
            Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text(vals[i] > 0 ? _f0(vals[i]) : '', style: TextStyle(fontSize: 10, color: c.mu)),
              const SizedBox(height: 2),
              TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: vals[i] / mx),
                  duration: Duration(milliseconds: 500 + i * 60),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => Container(
                      width: 18,
                      height: 70 * v + (vals[i] > 0 ? 3 : 0),
                      decoration: BoxDecoration(
                          color: vals[i] == 0 ? c.c2 : (isK && goal > 0 && vals[i] > goal ? kBad : tone),
                          borderRadius: BorderRadius.circular(6)))),
              const SizedBox(height: 4),
              Text(lbl[days[i].weekday - 1], style: TextStyle(fontSize: 11, color: i == 6 ? c.ac : c.mu, fontWeight: i == 6 ? FontWeight.w800 : FontWeight.w400))
            ]))
        ]));
  }

  Widget _entry(BuildContext c, Map x, String mk, String unit) {
    final g = num0(x['g']);
    return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.only(right: 12, left: 4, top: 4, bottom: 4),
        decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(8)),
              child: Text(timeOf(x['id']), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.ac))),
          const SizedBox(width: 10),
          Expanded(
              child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: g > 0 ? () => _editG(c, x) : null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${x['n']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                    Text('${g > 0 ? '${_f0(g)} جم • ' : ''}${_f0(num0(x['k']))} kcal • ب ${_f0(num0(x['p']))}${mk == 'c' ? ' • ك ${_f0(num0(x['c']))}' : ''}${mk == 'f' ? ' • د ${_f0(num0(x['f']))}' : ''}${g > 0 ? '  ✎' : ''}', style: TextStyle(color: c.mu, fontSize: 12))
                  ]))),
          IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'كرر',
              onPressed: () {
                store.foods.add({...Map<String, dynamic>.from(x), 'id': DateTime.now().millisecondsSinceEpoch, 'date': today()});
                HapticFeedback.lightImpact();
                store.touch();
              },
              icon: Icon(Icons.replay, color: c.mu, size: 20)),
          IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () {
                final at = store.foods.indexOf(x);
                store.foods.remove(x);
                store.touch();
                ScaffoldMessenger.of(c).showSnackBar(SnackBar(
                    content: Text('اتحذف ${x['n']}'),
                    action: SnackBarAction(
                        label: 'تراجع',
                        onPressed: () {
                          store.foods.insert(at < 0 || at > store.foods.length ? store.foods.length : at, x);
                          store.touch();
                        })));
              },
              icon: Icon(Icons.delete_outline, color: c.mu, size: 20))
        ]));
  }

  Future<void> _editG(BuildContext c, Map x) async {
    final old = num0(x['g']);
    final v = await askNum(c, 'كمية ${x['n']} (جم)', 'مثال: 150', init: old);
    if (v == null) return;
    if (v <= 0 || v > 10000) {
      if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اكتب كمية من 1 إلى 10000 جم')));
      return;
    }
    final r = v / old;
    for (final k in const ['k', 'p', 'c', 'f']) {
      x[k] = num0(x[k]) * r;
    }
    x['g'] = v;
    store.touch();
  }
}

// ───────────────────────── حاسبة الاحتياج (تُطبَّق على الحلقات) ─────────────────────────
class GoalCalcPage extends StatefulWidget {
  const GoalCalcPage({super.key});
  @override
  State<GoalCalcPage> createState() => _GCS();
}

class _GCS extends State<GoalCalcPage> {
  final age = TextEditingController(), h = TextEditingController(), w = TextEditingController();
  String sex = 'm', act = '1.55', goal = 'keep';
  String msg = '';
  Map<String, double>? res;
  bool minor = false;

  @override
  void initState() {
    super.initState();
    final p = store.db['profile'];
    if (p is Map) {
      if (p['age'] != null) age.text = '${p['age']}';
      if (p['h'] != null) h.text = '${p['h']}';
      if (p['w'] != null) w.text = '${p['w']}';
      sex = '${p['sex'] ?? 'm'}';
      act = '${p['act'] ?? '1.55'}';
      goal = '${p['goal'] ?? 'keep'}';
    }
    final body = store.db['body'] as List;
    if (w.text.isEmpty && body.isNotEmpty) w.text = '${num0(body.last['kg'])}';
  }

  @override
  void dispose() {
    age.dispose();
    h.dispose();
    w.dispose();
    super.dispose();
  }

  void calc() {
    final a = toNum(age.text), hh = toNum(h.text), ww = toNum(w.text);
    if (a == null || hh == null || ww == null || a < 10 || a > 90 || hh < 120 || hh > 230 || ww < 30 || ww > 300) {
      setState(() {
        msg = 'راجع الأرقام: السن 10–90، الطول 120–230 سم، الوزن 30–300 كجم.';
        res = null;
      });
      return;
    }
    // معادلة Mifflin-St Jeor (تقدير)
    final bmr = 10 * ww + 6.25 * hh - 5 * a + (sex == 'm' ? 5 : -161);
    final tdee = bmr * double.parse(act);
    store.db['profile'] = {'age': a, 'h': hh, 'w': ww, 'sex': sex, 'act': act, 'goal': goal};
    store.touch();
    if (a < 18) {
      setState(() {
        minor = true;
        res = {'tdee': tdee.roundToDouble()};
        msg = 'تحت 18 سنة جسمك لسه بيكبر، فمش بنحدد هدف سعرات أو نزول وزن صارم. ده تقدير لسعرات الثبات بس، والأفضل تتابع مع مدرب أو أخصائي تغذية.';
      });
      return;
    }
    var target = goal == 'cut' ? tdee * .85 : goal == 'build' ? tdee * 1.10 : tdee;
    final floor = sex == 'm' ? 1500.0 : 1200.0;
    var note = '';
    if (target < floor) {
      target = floor;
      note = '\nرفعنا الهدف للحد الأدنى الآمن العام (${floor.round()}) لأن الرقم طلع أقل منه.';
    }
    final pPerKg = goal == 'cut' ? 2.0 : goal == 'build' ? 1.8 : 1.5;
    final p = (pPerKg * ww).roundToDouble();
    final f = (target * .25 / 9).roundToDouble();
    final cc = ((target - p * 4 - f * 9) / 4).clamp(0, 2000).roundToDouble();
    setState(() {
      minor = false;
      res = {'tdee': tdee.roundToDouble(), 'k': target.roundToDouble(), 'p': p, 'c': cc, 'f': f};
      msg = 'تقديرات عامة لشخص بالغ سليم (معادلة Mifflin-St Jeor + نشاطك). مش بديل لطبيب أو أخصائي تغذية.$note';
    });
  }

  @override
  Widget build(BuildContext c) {
    final r = res;
    return Scaffold(
        appBar: AppBar(title: const Text('احتياجك من السعرات والبروتين')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            drop(c, sex, const {'m': 'ذكر', 'f': 'أنثى'}, (v) => setState(() => sex = v)),
            gap(8),
            row2(field(c, age, 'السن', nm: true), field(c, h, 'الطول سم', nm: true)),
            gap(8),
            field(c, w, 'الوزن كجم', nm: true),
            gap(8),
            drop(c, act, const {
              '1.2': 'قليل الحركة (مكتب، بدون تمرين)',
              '1.375': 'نشاط خفيف (تمرين 1–3 أيام)',
              '1.55': 'متوسط (تمرين 3–5 أيام)',
              '1.725': 'عالي (تمرين 6–7 أيام)',
              '1.9': 'عالي جدًا (مجهود بدني + تمرين)'
            }, (v) => setState(() => act = v)),
            gap(8),
            drop(c, goal, const {'cut': 'تقليل دهون تدريجي (-15%)', 'keep': 'ثبات الوزن', 'build': 'بناء عضل (+10%)'}, (v) => setState(() => goal = v)),
            gap(10),
            btn(c, 'احسب', calc, i: Icons.calculate)
          ])),
          if (r != null)
            TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 450),
                builder: (_, v, ch) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: ch)),
                child: card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('سعرات الثبات (TDEE): ${r['tdee']!.round()} kcal', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
                  if (!minor) ...[
                    gap(10),
                    Text('هدفك اليومي المقترح', style: TextStyle(color: c.mu)),
                    gap(6),
                    Row(children: [
                      Expanded(child: statBox(c, '${r['k']!.round()}', 'سعرة')),
                      const SizedBox(width: 6),
                      Expanded(child: statBox(c, '${r['p']!.round()}', 'بروتين جم')),
                      const SizedBox(width: 6),
                      Expanded(child: statBox(c, '${r['c']!.round()}', 'كارب جم')),
                      const SizedBox(width: 6),
                      Expanded(child: statBox(c, '${r['f']!.round()}', 'دهون جم')),
                    ]),
                    gap(12),
                    btn(c, 'طبّقهم على الحلقات والأهداف', () {
                      store.goals['kcal'] = r['k'];
                      store.goals['p'] = r['p'];
                      store.goals['c'] = r['c'];
                      store.goals['f'] = r['f'];
                      store.touch();
                      HapticFeedback.mediumImpact();
                      ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اتحدّثت أهدافك والحلقات في الرئيسية')));
                      Navigator.pop(c);
                    }, i: Icons.flag)
                  ]
                ]))),
          if (msg.isNotEmpty) Text(msg, style: TextStyle(color: c.mu, fontSize: 12.5, height: 1.6))
        ]));
  }
}
