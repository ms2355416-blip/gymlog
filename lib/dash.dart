import 'package:flutter/material.dart';
import 'store.dart';
import 'ui.dart';
import 'nut.dart' show meals;

/// أقسام لوحة التحكم الإضافية في الصفحة الرئيسية.
/// كل القيم من بيانات المستخدم المسجلة فعلًا، وما لم يُسجَّل يظهر "—" ولا يُخمَّن.
Widget dashExtra(BuildContext c, {required List foods, required Map goals}) {
  double sm(String k) => foods.fold(0.0, (a, x) => a + num0(x[k]));
  return Column(children: [
    _macros(c, sm, goals),
    _mealsCard(c, foods),
    _dayLog(c),
    _weekly(c),
  ]);
}

Widget _macros(BuildContext c, double Function(String) sm, Map g) => card(
    c,
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('الماكروز اليوم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
      gap(10),
      progBar(c, 'بروتين', sm('p'), num0(g['p']), 'جم', col: kGood),
      progBar(c, 'كربوهيدرات', sm('c'), num0(g['c']), 'جم'),
      progBar(c, 'دهون', sm('f'), num0(g['f']), 'جم', col: kWarn),
    ]));

Widget _mealsCard(BuildContext c, List foods) {
  if (foods.isEmpty) {
    return card(c, emptyState(c, Icons.restaurant_menu, 'لسه مسجلتش أكل النهاردة', 'سجّل وجبة أو امسح باركود منتج', action: 'أضف وجبة', onTap: () => store.go(2, n: 1)));
  }
  return card(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('وجبات اليوم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(8),
        for (final m in meals)
          if (foods.any((x) => x['meal'] == m))
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(m, style: TextStyle(color: c.tx))),
                  Text('${foods.where((x) => x['meal'] == m).length} صنف', style: TextStyle(color: c.mu, fontSize: 12.5)),
                  const SizedBox(width: 10),
                  Text('${foods.where((x) => x['meal'] == m).fold(0.0, (a, x) => a + num0(x['k'])).round()} kcal',
                      style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                ]))
      ]));
}

Widget _dayBox(BuildContext c, IconData i, String l, String v, VoidCallback f) => Expanded(
    child: GestureDetector(
        onTap: f,
        child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Icon(i, color: c.ac),
              const SizedBox(height: 4),
              Text(v, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.tx)),
              Text(l, style: TextStyle(fontSize: 12, color: c.mu)),
            ]))));

Widget _dayLog(BuildContext c) {
  final sl = store.dayVal('sleep'), st = store.dayVal('steps');
  Future<void> edit(String key, String title, String hint, double max, double cur) async {
    final v = await askNum(c, title, hint, init: cur);
    if (v == null) return;
    if (v > max) {
      if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('القيمة غير منطقية (الحد الأقصى ${max.round()})')));
      return;
    }
    store.setDayVal(key, v);
  }

  return card(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('نشاطك اليوم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(10),
        Row(children: [
          _dayBox(c, Icons.bedtime, 'ساعات النوم', sl == 0 ? '—' : sl.toStringAsFixed(sl % 1 == 0 ? 0 : 1), () => edit('sleep', 'ساعات النوم', 'مثال: 7.5', 24, sl)),
          const SizedBox(width: 8),
          _dayBox(c, Icons.directions_walk, 'الخطوات', st == 0 ? '—' : '${st.round()}', () => edit('steps', 'عدد الخطوات', 'مثال: 6500', 100000, st)),
        ]),
        gap(6),
        Text('اضغط على أي مربع لإدخال القيمة يدويًا.', style: TextStyle(fontSize: 11.5, color: c.mu)),
      ]));
}

Widget _weekly(BuildContext c) {
  final now = DateTime.now();
  final sun = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday % 7));
  final w0 = iso(sun), p0 = iso(sun.subtract(const Duration(days: 7)));
  final cur = store.sets.where((s) => (s['date'] as String).compareTo(w0) >= 0).toList();
  final prev = store.sets.where((s) => (s['date'] as String).compareTo(p0) >= 0 && (s['date'] as String).compareTo(w0) < 0).toList();
  int days(List l) => l.map((s) => s['date']).toSet().length;
  int vol(List l) => l.fold(0.0, (a, s) => a + num0(s['w']) * num0(s['r'])).round();
  final fk = store.foods.where((x) => (x['date'] as String).compareTo(w0) >= 0).toList();
  final fd = fk.map((x) => x['date']).toSet().length;
  final avgK = fd == 0 ? null : (fk.fold(0.0, (a, x) => a + num0(x['k'])) / fd).round();

  String diff(int a, int b) => b == 0 ? '' : (a >= b ? ' (+${a - b} عن الماضي)' : ' (${a - b} عن الماضي)');
  Widget line(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [Expanded(child: Text(l, style: TextStyle(color: c.mu))), Text(v, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))]));

  if (cur.isEmpty && prev.isEmpty && avgK == null) {
    return card(c, emptyState(c, Icons.insights, 'ملخص الأسبوع هيظهر هنا', 'بعد ما تسجل أول تمرين أو وجبة'));
  }
  return card(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ملخص الأسبوع', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(6),
        line('أيام التمرين', '${days(cur)}${diff(days(cur), days(prev))}'),
        line('حجم التمرين (كجم)', '${vol(cur)}${diff(vol(cur), vol(prev))}'),
        line('متوسط السعرات اليومي', avgK == null ? '—' : '$avgK kcal'),
      ]));
}
