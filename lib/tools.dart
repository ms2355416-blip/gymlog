import 'auth.dart';
import 'ai/model_page.dart';
import 'update.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'data.dart';
import 'foodsearch.dart' show toNum;
import 'notify.dart';
import 'sync.dart';
import 'store.dart';
import 'ui.dart';

const _wd = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _mo = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

String arDay(DateTime d) => '${_wd[d.weekday - 1]} ${d.day} ${_mo[d.month - 1]}';

String greeting() {
  final h = DateTime.now().hour;
  if (h < 5) return 'لسه صاحي؟ الراحة مهمة';
  if (h < 12) return 'صباح الخير';
  if (h < 17) return 'نهارك سعيد';
  if (h < 21) return 'مساء الخير';
  return 'تصبح على خير';
}

// ───────────────────────── الأدوات (حاسبات) ─────────────────────────
class ToolsPage extends StatefulWidget {
  const ToolsPage({super.key});
  @override
  State<ToolsPage> createState() => _TS();
}

class _TS extends State<ToolsPage> {
  int tool = 0;
  final a = TextEditingController(), b = TextEditingController(), d = TextEditingController(), e = TextEditingController();
  String sex = 'm', goal = 'build', out = '';
  double pMid = 0, wMl = 0;

  void reset(int i) {
    for (final t in [a, b, d, e]) {
      t.clear();
    }
    setState(() {
      tool = i;
      out = '';
      pMid = 0;
      wMl = 0;
    });
  }

  double lg(double x) => math.log(x) / math.ln10;

  void calc() {
    final x = toNum(a.text), y = toNum(b.text), z = toNum(d.text), w = toNum(e.text);
    String r = '';
    if (tool == 0) {
      final reps = int.tryParse(b.text);
      if (x == null || reps == null || x <= 0 || reps < 1 || reps > 30) {
        setState(() => out = 'اكتب الوزن وعدد تكرارات من 1 لـ 30');
        return;
      }
      final ep = x * (1 + reps / 30);
      final bz = reps < 37 ? x * 36 / (37 - reps) : ep;
      final avg = (ep + bz) / 2;
      r = 'أقصى وزن تقديري لمرة واحدة: ${avg.toStringAsFixed(1)} كجم\n';
      const pc = [95, 90, 85, 80, 75, 70, 65, 60];
      const rp = [2, 4, 6, 8, 10, 12, 15, 20];
      for (var i = 0; i < pc.length; i++) {
        r += '\n${pc[i]}% = ${(avg * pc[i] / 100).toStringAsFixed(1)} كجم  (حوالي ${rp[i]} تكرار)';
      }
      r += '\n\nتقدير تقريبي، وبيبقى أدق مع تكرارات قليلة (أقل من 10).';
    } else if (tool == 1) {
      if (x == null || y == null || x <= 0 || y <= 0) {
        setState(() => out = 'اكتب الوزن والطول');
        return;
      }
      final m = y / 100;
      final bmi = x / (m * m);
      String cat;
      if (bmi < 18.5) {
        cat = 'أقل من الطبيعي';
      } else if (bmi < 25) {
        cat = 'طبيعي';
      } else if (bmi < 30) {
        cat = 'زيادة وزن';
      } else {
        cat = 'سمنة';
      }
      r = 'مؤشر كتلة الجسم: ${bmi.toStringAsFixed(1)} ($cat)\nالوزن الطبيعي لطولك: ${(18.5 * m * m).toStringAsFixed(1)} – ${(24.9 * m * m).toStringAsFixed(1)} كجم\n\nملاحظة: المؤشر مش بيفرّق بين العضل والدهون، فممكن يطلّع رقم عالي للرياضيين.';
    } else if (tool == 2) {
      if (x == null || y == null || z == null || z <= y || (sex == 'f' && (w == null))) {
        setState(() => out = 'اكتب الطول والرقبة والوسط${sex == 'f' ? ' والورك' : ''} (الوسط لازم يكون أكبر من الرقبة)');
        return;
      }
      double bf;
      if (sex == 'm') {
        bf = 495 / (1.0324 - 0.19077 * lg(z - y) + 0.15456 * lg(x)) - 450;
      } else {
        bf = 495 / (1.29579 - 0.35004 * lg(z + (w ?? 0) - y) + 0.221 * lg(x)) - 450;
      }
      if (bf.isNaN || bf.isInfinite || bf < 2 || bf > 60) {
        setState(() => out = 'القياسات غير منطقية، راجعها وجرّب تاني');
        return;
      }
      String cat;
      if (sex == 'm') {
        cat = bf < 14 ? 'رياضي' : bf < 18 ? 'لياقة كويسة' : bf < 25 ? 'متوسط' : 'مرتفع';
      } else {
        cat = bf < 21 ? 'رياضية' : bf < 25 ? 'لياقة كويسة' : bf < 32 ? 'متوسط' : 'مرتفع';
      }
      r = 'نسبة الدهون التقديرية: ${bf.toStringAsFixed(1)}% ($cat)\n\nمعادلة البحرية الأمريكية، تقدير بس. اقيس الوسط عند السرة والرقبة تحت الحنجرة.';
    } else if (tool == 3) {
      if (x == null || x < 10 || x > 100) {
        setState(() => out = 'اكتب سنك');
        return;
      }
      final mx = 220 - x;
      const zn = ['إحماء وتعافي', 'حرق دهون', 'لياقة قلبية', 'تحمل عالي', 'مجهود أقصى'];
      const lo = [50, 60, 70, 80, 90], hi = [60, 70, 80, 90, 100];
      r = 'أقصى نبض تقديري: ${mx.round()} ن/د\n';
      for (var i = 0; i < 5; i++) {
        r += '\nمنطقة ${i + 1} (${lo[i]}% – ${hi[i]}%): ${(mx * lo[i] / 100).round()} – ${(mx * hi[i] / 100).round()}  (${zn[i]})';
      }
      r += '\n\nتقدير عام، ومش بديل لرأي الطبيب لو عندك مشكلة في القلب.';
    } else {
      if (x == null || x < 30 || x > 300) {
        setState(() => out = 'اكتب وزنك (من 30 إلى 300 كجم)');
        return;
      }
      double lo, hi;
      if (goal == 'build') {
        lo = 1.6;
        hi = 2.0;
      } else if (goal == 'cut') {
        lo = 1.6;
        hi = 2.0;
      } else {
        lo = 1.2;
        hi = 1.6;
      }
      pMid = ((lo + hi) / 2 * x).roundToDouble();
      wMl = (x * 35 + 600).roundToDouble();
      r = 'البروتين: ${(lo * x).round()} – ${(hi * x).round()} جم في اليوم\nالمياه: حوالي ${(wMl / 1000).toStringAsFixed(1)} لتر (شامل التمرين)\n\nأرقام إرشادية للأصحاء، وتتغير حسب حالتك.';
    }
    setState(() => out = r);
  }

  @override
  Widget build(BuildContext c) {
    Widget form;
    if (tool == 0) {
      form = row2(field(c, a, 'الوزن كجم', nm: true), field(c, b, 'عدد التكرارات', nm: true));
    } else if (tool == 1) {
      form = row2(field(c, a, 'الوزن كجم', nm: true), field(c, b, 'الطول سم', nm: true));
    } else if (tool == 2) {
      form = Column(children: [
        drop(c, sex, {'m': 'ذكر', 'f': 'أنثى'}, (v) => setState(() => sex = v)),
        gap(8),
        row2(field(c, a, 'الطول سم', nm: true), field(c, b, 'الرقبة سم', nm: true)),
        gap(8),
        row2(field(c, d, 'الوسط سم', nm: true), field(c, e, 'الورك سم (للإناث)', nm: true))
      ]);
    } else if (tool == 3) {
      form = field(c, a, 'السن', nm: true);
    } else {
      form = Column(children: [
        field(c, a, 'وزنك كجم', nm: true),
        gap(8),
        drop(c, goal, {'build': 'بناء عضل', 'cut': 'تقليل دهون تدريجي', 'keep': 'ثبات'}, (v) => setState(() => goal = v))
      ]);
    }
    return Scaffold(
        appBar: AppBar(title: const Text('أدوات وحاسبات')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < 5; i++)
                  Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, const ['أقصى وزن 1RM', 'BMI', 'نسبة الدهون', 'منطقة النبض', 'احتياجك اليومي'][i], tool == i, () => reset(i)))
              ])),
          gap(12),
          card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            form,
            gap(10),
            btn(c, 'احسب', calc, i: Icons.calculate),
            if (out.isNotEmpty) ...[
              gap(12),
              Text(out, style: TextStyle(color: c.tx, height: 1.7)),
              if (tool == 4 && pMid > 0) ...[
                gap(10),
                btn(c, 'احفظهم كأهدافي', () {
                  store.goals['p'] = pMid;
                  store.goals['w'] = wMl;
                  store.touch();
                  ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اتحفظ هدف البروتين والمياه')));
                }, ghost: true, i: Icons.flag)
              ]
            ]
          ]))
        ]));
  }
}

// ───────────────────────── سجل التمارين ─────────────────────────
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const Text('سجل التمارين')),
      body: ListenableBuilder(
          listenable: store,
          builder: (ctx, _) {
            final by = <String, List>{};
            for (final s in store.sets) {
              (by[s['date'] as String] ??= []).add(s);
            }
            final ds = by.keys.toList()..sort((x, y) => y.compareTo(x));
            if (ds.isEmpty) {
              return Center(child: Text('مفيش تمارين متسجلة لسه', style: TextStyle(color: c.mu)));
            }
            return ListView(padding: const EdgeInsets.all(14), children: [
              for (final dt in ds.take(60))
                card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(arDay(DateTime.parse(dt)), style: TextStyle(fontWeight: FontWeight.w800, color: c.tx))),
                    Text('${by[dt]!.length} مجموعة • ${store.volumeOn(dt).round()} كجم', style: TextStyle(color: c.mu, fontSize: 12.5))
                  ]),
                  gap(6),
                  for (final ex in by[dt]!.map((s) => s['ex'] as String).toSet())
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(padding: EdgeInsets.only(top: 2, left: 8), child: DbIcon(size: 18)),
                          Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(ex, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                            Text(by[dt]!.where((s) => s['ex'] == ex).map((s) => '${s['w']}×${s['r']}').join('   '), style: TextStyle(color: c.mu, fontSize: 13))
                          ]))
                        ]))
                ]))
            ]);
          }));
}

// ───────────────────────── الإنجازات ─────────────────────────
Widget achievements(BuildContext c) {
  final days = store.sets.map((s) => s['date']).toSet().length;
  final totalSets = store.sets.length;
  final vol = store.sets.fold(0.0, (t, s) => t + num0(s['w']) * num0(s['r']));
  final best = store.bestStreak();
  final foodDays = store.foods.map((x) => x['date']).toSet().length;
  final bodyN = (store.db['body'] as List).length;
  final photoN = (store.db['photos'] as List).length;
  final items = <List<dynamic>>[
    [Icons.flag, 'أول تمرين', totalSets > 0],
    [Icons.local_fire_department, '3 أيام متتالية', best >= 3],
    [Icons.whatshot, 'أسبوع بدون توقف', best >= 7],
    [Icons.calendar_month, '10 أيام تمرين', days >= 10],
    [Icons.looks_one, '100 مجموعة', totalSets >= 100],
    [Icons.scale, '10 طن حديد', vol >= 10000],
    [Icons.restaurant, 'سجل أكلك 7 أيام', foodDays >= 7],
    [Icons.monitor_weight, 'تابع وزنك', bodyN >= 3],
    [Icons.photo_camera, 'صور التقدم', photoN >= 1]
  ];
  final got = items.where((x) => x[2] == true).length;
  return card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      Expanded(child: Text('إنجازاتك', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
      Text('$got / ${items.length}', style: TextStyle(color: c.ac, fontWeight: FontWeight.w800))
    ]),
    Text('أطول سلسلة أيام: $best • إجمالي أيام التمرين: $days', style: TextStyle(color: c.mu, fontSize: 12.5)),
    gap(10),
    GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.05,
        children: [
          for (final x in items)
            Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: x[2] == true ? kAc.withOpacity(.14) : c.c2,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: x[2] == true ? kAc.withOpacity(.5) : c.ln)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(x[2] == true ? x[0] as IconData : Icons.lock_outline, color: x[2] == true ? kAc : c.mu, size: 26),
                  const SizedBox(height: 4),
                  Text('${x[1]}', textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11.5, color: x[2] == true ? c.tx : c.mu))
                ]))
        ])
  ]));
}

// ───────────────────────── الإعدادات ─────────────────────────
Widget _setting(BuildContext c, BuildContext ctx, IconData i, String t, Widget page) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(i, color: ctx.mu),
    title: Text(t, style: TextStyle(color: ctx.tx)),
    trailing: Icon(Icons.chevron_right, color: ctx.mu),
    onTap: () {
      Navigator.pop(ctx);
      Navigator.push(c, MaterialPageRoute(builder: (_) => page));
    });

void showSettings(BuildContext c) {
  showModalBottomSheet(
      context: c,
      backgroundColor: c.bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => ListenableBuilder(
          listenable: store,
          builder: (ctx, _) => SafeArea(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('الإعدادات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ctx.tx)),
                    gap(12),
                    Text('شكل التطبيق', style: TextStyle(color: ctx.mu)),
                    gap(6),
                    chipsWrap([
                      for (var i = 0; i < 3; i++)
                        pill(ctx, const ['تلقائي (حسب الموبايل)', 'داكن', 'فاتح'][i], store.themeIdx == i, () {
                          store.db['theme'] = i;
                          store.touch();
                        })
                    ]),
                    gap(8),
                    Padding(padding: const EdgeInsets.only(top: 16, bottom: 2), child: Text('الحساب', style: TextStyle(fontSize: 13, color: ctx.mu))),
                    _setting(c, ctx, Icons.person_outline, 'الحساب', const AccountPage()),
                    Padding(padding: const EdgeInsets.only(top: 16, bottom: 2), child: Text('التطبيق', style: TextStyle(fontSize: 13, color: ctx.mu))),
                    _setting(c, ctx, Icons.notifications_outlined, 'التذكيرات والإشعارات', const NotifPage()),
                    _setting(c, ctx, Icons.offline_bolt_outlined, 'المساعد بدون إنترنت', const ModelPage()),
                    _setting(c, ctx, Icons.system_update, 'تحديث التطبيق', const UpdatePage()),
                    Padding(padding: const EdgeInsets.only(top: 16, bottom: 2), child: Text('البيانات', style: TextStyle(fontSize: 13, color: ctx.mu))),
                    _setting(c, ctx, Icons.cloud_sync_outlined, 'المزامنة السحابية', const SyncPage()),
                    gap(12),
                    Text('VYRO 1.9', style: TextStyle(color: ctx.mu, fontSize: 12.5))
                  ])))));
}
