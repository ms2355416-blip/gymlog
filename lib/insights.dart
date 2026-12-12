import 'package:flutter/material.dart';
import 'data.dart';
import 'store.dart';
import 'ui.dart';

// كل الأرقام هنا من بياناتك المسجلة فقط. اللي ما اتسجلش بيظهر "—" ومش بيتخمّن.

int _daysAgo(String date) {
  final n = DateTime.now();
  final t0 = DateTime(n.year, n.month, n.day);
  final d = DateTime.parse(date);
  return (t0.difference(DateTime(d.year, d.month, d.day)).inHours / 24).round();
}

// ───────────────────────── خريطة النشاط (Heatmap) ─────────────────────────
Widget heatmapCard(BuildContext c) {
  const weeks = 18;
  final now = DateTime.now();
  final today0 = DateTime(now.year, now.month, now.day);
  final sunThis = today0.subtract(Duration(days: today0.weekday % 7));
  final tr = <String>{for (final s in store.sets) '${s['date']}'};
  final fd = <String>{for (final x in store.foods) '${x['date']}'};
  final sl = store.db['sleep'] as Map, st = store.db['steps'] as Map;

  int score(String d) => (tr.contains(d) ? 1 : 0) + (fd.contains(d) ? 1 : 0) + ((num0(sl[d]) > 0 || num0(st[d]) > 0) ? 1 : 0);

  var active = 0;
  for (var i = 0; i < weeks * 7; i++) {
    final d = sunThis.subtract(Duration(days: i - 6 + 0));
    if (d.isAfter(today0)) continue;
    if (score(iso(d)) > 0) active++;
  }

  return card(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('خريطة نشاطك', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        Text('كل مربع يوم. الأغمق = تمرين + أكل + نشاط مسجّل.', style: TextStyle(color: c.mu, fontSize: 12)),
        gap(10),
        LayoutBuilder(builder: (ctx, cons) {
          final cell = ((cons.maxWidth - weeks * 3) / weeks).floorToDouble().clamp(8.0, 18.0).toDouble();
          return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var w = 0; w < weeks; w++)
              Column(children: [
                for (var r = 0; r < 7; r++)
                  Builder(builder: (_) {
                    final d = sunThis.subtract(Duration(days: (weeks - 1 - w) * 7)).add(Duration(days: r));
                    if (d.isAfter(today0)) return SizedBox(width: cell + 3, height: cell + 3);
                    final key = iso(d);
                    final sc = score(key);
                    final col = sc == 0 ? c.c2 : kAc.withOpacity(sc == 1 ? .3 : sc == 2 ? .6 : 1.0);
                    return GestureDetector(
                        onTap: () => ScaffoldMessenger.of(c).showSnackBar(SnackBar(
                            duration: const Duration(seconds: 2),
                            content: Text('$key — ${tr.contains(key) ? 'تمرين ✓' : 'بدون تمرين'} • ${fd.contains(key) ? 'أكل متسجل ✓' : 'بدون أكل'}'))),
                        child: Container(
                            width: cell,
                            height: cell,
                            margin: const EdgeInsets.all(1.5),
                            decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(3))));
                  })
              ])
          ]);
        }),
        gap(8),
        Text('$active يوم فيه نشاط مسجّل في آخر $weeks أسبوع. اليوم الفاضي مش عيب، مجرد يوم راحة أو ما اتسجلش.', style: TextStyle(color: c.mu, fontSize: 12))
      ]));
}

// ───────────────────────── تقرير أسبوعي ذكي ─────────────────────────
Widget weeklyReportCard(BuildContext c) {
  final now = DateTime.now();
  final t0 = DateTime(now.year, now.month, now.day);
  final sun = t0.subtract(Duration(days: t0.weekday % 7));
  final w0 = iso(sun), p0 = iso(sun.subtract(const Duration(days: 7)));
  bool inCur(String d) => d.compareTo(w0) >= 0;
  bool inPrev(String d) => d.compareTo(p0) >= 0 && d.compareTo(w0) < 0;

  List sets(bool Function(String) f) => store.sets.where((s) => f('${s['date']}')).toList();
  List foods(bool Function(String) f) => store.foods.where((x) => f('${x['date']}')).toList();
  final sc = sets(inCur), sp = sets(inPrev), fc = foods(inCur), fp = foods(inPrev);
  if (sc.isEmpty && sp.isEmpty && fc.isEmpty && fp.isEmpty) return const SizedBox.shrink();

  int days(List l) => l.map((x) => x['date']).toSet().length;
  double vol(List l) => l.fold(0.0, (a, s) => a + num0(s['w']) * num0(s['r']));
  double? avg(List l, String k) {
    final d = days(l);
    return d == 0 ? null : l.fold(0.0, (a, x) => a + num0(x[k])) / d;
  }

  double? mapAvg(String key, bool Function(String) f) {
    final m = store.db[key] as Map;
    final v = [for (final e in m.entries) if (f('${e.key}') && num0(e.value) > 0) num0(e.value)];
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  Widget line(String l, double? a, double? b, {String u = '', bool lowerIsBetter = false, int dec = 0}) {
    String f(double? x) => x == null ? '—' : x.toStringAsFixed(dec);
    Widget arrow = const SizedBox.shrink();
    if (a != null && b != null && b != 0) {
      final d = a - b;
      if (d.abs() > 0.0001) {
        final up = d > 0;
        // الألوان محايدة: السهم بيوضح الاتجاه فقط، مش حكم (ممكن الزيادة أو النقص يكون هو المطلوب)
        arrow = Text(up ? ' ▲' : ' ▼', style: TextStyle(color: c.mu, fontSize: 11));
      }
    }
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(l, style: TextStyle(color: c.mu))),
          Text('${f(a)}$u', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
          arrow,
          const SizedBox(width: 10),
          SizedBox(width: 74, child: Text('قبلها: ${f(b)}', style: TextStyle(fontSize: 11.5, color: c.mu)))
        ]));
  }

  return card(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('تقريرك الأسبوعي', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        Text('من الأحد لحد النهاردة مقارنة بالأسبوع اللي قبله.', style: TextStyle(color: c.mu, fontSize: 12)),
        gap(6),
        line('أيام التمرين', days(sc).toDouble(), days(sp).toDouble()),
        line('عدد المجموعات', sc.length.toDouble(), sp.length.toDouble()),
        line('حجم التمرين (كجم)', vol(sc), vol(sp)),
        line('أيام تسجيل الأكل', days(fc).toDouble(), days(fp).toDouble()),
        line('متوسط السعرات', avg(fc, 'k'), avg(fp, 'k'), u: ' kcal'),
        line('متوسط البروتين', avg(fc, 'p'), avg(fp, 'p'), u: ' جم'),
        line('متوسط النوم', mapAvg('sleep', inCur), mapAvg('sleep', inPrev), u: ' س', dec: 1),
        line('متوسط الخطوات', mapAvg('steps', inCur), mapAvg('steps', inPrev)),
        gap(4),
        Text('الأسهم بتوضح الاتجاه بس. الأرقام من تسجيلاتك، والأيام اللي ما اتسجلتش مش محسوبة.', style: TextStyle(color: c.mu, fontSize: 11.5))
      ]));
}

// ───────────────────────── تاريخ تدريب كل عضلة ─────────────────────────
class MuscleHistoryPage extends StatefulWidget {
  const MuscleHistoryPage({super.key});
  @override
  State<MuscleHistoryPage> createState() => _MHS();
}

class _MHS extends State<MuscleHistoryPage> {
  String m = 'chest';
  static const _ms = ['chest', 'back', 'shoulders', 'biceps', 'triceps', 'forearms', 'abs', 'glutes', 'quads', 'hams', 'calves'];

  @override
  Widget build(BuildContext c) {
    final mine = [
      for (final s in store.sets)
        if (BY[s['ex']]?.pri == m) s
    ];
    final dates = mine.map((s) => '${s['date']}').toSet().toList()..sort();
    final byEx = <String, List>{};
    for (final s in mine) {
      (byEx['${s['ex']}'] ??= []).add(s);
    }
    final last30 = mine.where((s) => _daysAgo('${s['date']}') <= 30).toList();
    final wkSets = mine.where((s) => _daysAgo('${s['date']}') <= 6).length;
    double vol(List l) => l.fold(0.0, (a, s) => a + num0(s['w']) * num0(s['r']));
    final exs = byEx.entries.toList()..sort((a, b) => ('${b.value.last['date']}').compareTo('${a.value.last['date']}'));

    return Scaffold(
        appBar: AppBar(title: const Text('تاريخ تدريب العضلات')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [for (final x in _ms) Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, gName[x] ?? x, m == x, () => setState(() => m = x)))])),
          gap(12),
          if (mine.isEmpty)
            card(c, emptyState(c, Icons.history, 'مفيش تدريب مسجّل لـ${gName[m]}', 'سجّل تمرين بيستهدفها وهيظهر تاريخها هنا.'))
          else ...[
            card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(gName[m] ?? m, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.tx)),
              gap(4),
              Text(() {
                final d = _daysAgo(dates.last);
                return 'آخر تدريب: ${dates.last} (${d == 0 ? 'النهاردة' : d == 1 ? 'امبارح' : 'من $d يوم'})';
              }(), style: TextStyle(color: c.mu)),
              gap(10),
              Row(children: [
                Expanded(child: statBox(c, '$wkSets', 'مجموعات آخر 7 أيام')),
                const SizedBox(width: 8),
                Expanded(child: statBox(c, '${last30.length}', 'مجموعات آخر 30 يوم')),
                const SizedBox(width: 8),
                Expanded(child: statBox(c, '${vol(last30).round()}', 'حجم 30 يوم (كجم)')),
              ]),
              gap(6),
              Text('الأرقام دي عدّ لما سجّلته بس. مش حكم إن التمرين كتير أو قليل، لأن ده بيتوقف على خبرتك وتعافيك.', style: TextStyle(color: c.mu, fontSize: 11.5))
            ])),
            h2(c, 'التمارين اللي نفّذتها'),
            for (final e in exs)
              card(c, Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.key, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                  Text('آخر مرة: ${e.value.last['date']} • ${e.value.length} مجموعة إجمالًا • حجم ${vol(e.value).round()} كجم', style: TextStyle(color: c.mu, fontSize: 12.5))
                ]))
              ]))
          ]
        ]));
  }
}
