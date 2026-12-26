import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'data.dart';
import 'store.dart';
import 'ui.dart';
import 'foodsearch.dart';
import 'scan.dart';
import 'sources.dart';
import 'bulk.dart' show BulkAddPage;
import 'kcal.dart';
import 'label.dart';

const meals = ['فطار', 'غداء', 'عشاء', 'سناك'];
const suppList = ['واي بروتين', 'كرياتين', 'أوميغا 3', 'فيتامين د', 'مالتي فيتامين', 'BCAA'];
const ua = {'User-Agent': 'GymLog/1.2 (github gymlog app)'};

double? fv(Map f, String k, double g) {
  final v = f[k];
  return v is num ? v.toDouble() * g / 100 : null;
}

String fmt(double? v, [String d = 'غير متاح']) =>
    v == null ? d : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));
Map<String, double> calcM(Map f, double g) =>
    {'k': fv(f, 'k', g) ?? 0.0, 'p': fv(f, 'p', g) ?? 0.0, 'c': fv(f, 'c', g) ?? 0.0, 'f': fv(f, 'f', g) ?? 0.0};
String mealNow() {
  final h = DateTime.now().hour;
  return h < 11 ? 'فطار' : h < 17 ? 'غداء' : h < 21 ? 'عشاء' : 'سناك';
}

Map<String, dynamic>? offMap(dynamic p) {
  if (p is! Map) return null;
  final n = (p['nutriments'] ?? {}) as Map;
  double? g(String k) {
    final v = n[k];
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  final brand = (p['brands'] ?? '').toString().split(',').first.trim();
  return {
    'n': '${p['product_name'] ?? 'منتج بدون اسم'}${brand.isEmpty ? '' : ' — $brand'}',
    'cat': 'Open Food Facts',
    'k': g('energy-kcal_100g'), 'p': g('proteins_100g'), 'c': g('carbohydrates_100g'),
    'f': g('fat_100g'), 'fi': g('fiber_100g'), 'su': g('sugars_100g')
  };
}

Widget macroBox(BuildContext c, Map f, double g) {
  Widget b(String l, String k) => Expanded(
      child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: c.c2, borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(fmt(fv(f, k, g), '—'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c.tx)),
            Text(l, style: TextStyle(fontSize: 11, color: c.mu))
          ])));
  return Column(children: [
    Row(children: [b('سعرة', 'k'), b('بروتين', 'p'), b('كارب', 'c'), b('دهون', 'f')]),
    const SizedBox(height: 6),
    Text('ألياف: ${fmt(fv(f, 'fi', g))} جم • سكريات: ${fmt(fv(f, 'su', g))} جم',
        style: TextStyle(fontSize: 13, color: c.mu))
,
    if (['sat', 'trans', 'na', 'salt'].any((k) => f[k] is num)) ...[
      const SizedBox(height: 4),
      Text('مشبعة: ${fmt(fv(f, 'sat', g))} جم • متحولة: ${fmt(fv(f, 'trans', g))} جم • صوديوم: ${fmt(fv(f, 'na', g))} مجم • ملح: ${fmt(fv(f, 'salt', g))} جم',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.mu))
    ]
  ]);
}

void showFood(BuildContext c, Map<String, dynamic> f) {
  showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => FoodSheet(f, host: c));
}

class FoodSheet extends StatefulWidget {
  final Map<String, dynamic> f;
  final BuildContext? host;
  const FoodSheet(this.f, {this.host, super.key});
  @override
  State<FoodSheet> createState() => _FS();
}

const _nutNames = {'k': 'سعرات', 'p': 'بروتين', 'c': 'كارب', 'f': 'دهون', 'fi': 'ألياف', 'su': 'سكريات'};

class _FS extends State<FoodSheet> {
  late final TextEditingController ctl = TextEditingController(text: '${widget.f['g0'] ?? 100}');
  String meal = mealNow(), err = '';
  String get base => '${widget.f['ul'] ?? 'جم'}';
  late String unit = base;
  bool done = false; // يمنع التسجيل المزدوج بالضغط المتكرر

  // وحدات إضافية اختيارية: اسم الوحدة -> عدد الجرامات (تأتي من مصدر البيانات فقط، لا تُخمَّن)
  Map<String, double> get units {
    final u = widget.f['units'];
    if (u is! Map) return {};
    return {for (final e in u.entries) if (e.value is num && (e.value as num) > 0) '${e.key}': (e.value as num).toDouble()};
  }

  double get qty => toNum(ctl.text) ?? 0;
  double get g => qty * (unit == base ? 1 : (units[unit] ?? 1));

  bool _valid() {
    final x = g;
    if (x <= 0 || x > 10000) {
      setState(() => err = 'اكتب كمية صحيحة (أكبر من صفر وحتى 10000 جم)');
      return false;
    }
    setState(() => err = '');
    return true;
  }

  void _step(double d) {
    final v = (qty + d).clamp(0, 10000).toDouble();
    ctl.text = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    setState(() => err = '');
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final f = widget.f;
    final isFav = (store.db['fav'] as List).any((x) => x['n'] == f['n']);
    final have = _nutNames.keys.where((k) => f[k] is num).length;
    final missing = _nutNames.entries.where((e) => f[e.key] is! num).map((e) => e.value).join('، ');
    final step = unit == base ? 10.0 : 1.0;
    return Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text('${f['n']}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c.tx))),
            IconButton(onPressed: () => Navigator.pop(c), icon: Icon(Icons.close, color: c.mu))
          ]),
          Text('المصدر: ${f['src'] ?? f['cat'] ?? 'مضاف يدويًا'} • القيم لكل 100 $base (تقريبية)', style: TextStyle(color: c.mu, fontSize: 13)),
          Text('اكتمال البيانات: $have من ${_nutNames.length}${missing.isEmpty ? '' : ' • غير متوفر: $missing'}', style: TextStyle(color: c.mu, fontSize: 12)),
          gap(10),
          macroBox(c, f, 100),
          if ('${f['img'] ?? ''}'.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network('${f['img']}', height: 90, fit: BoxFit.contain, cacheHeight: 180, errorBuilder: (_, __, ___) => const SizedBox.shrink())))),
          if ('${f['qty'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('حجم العبوة: ${f['qty']}', style: TextStyle(color: c.mu, fontSize: 12.5))),
          if (f['derived'] is List && (f['derived'] as List).isNotEmpty) Text('بعض القيم محسوبة من قيم أخرى (kJ إلى kcal أو ملح إلى صوديوم).', style: TextStyle(color: c.mu, fontSize: 12)),
          h2(c, 'الكمية'),
          Row(children: [
            IconButton(onPressed: () => _step(-step), icon: Icon(Icons.remove_circle_outline, color: c.mu)),
            Expanded(child: field(c, ctl, unit == base ? (base == 'مل' ? 'ملليلتر' : 'جرام') : 'عدد $unit', nm: true, on: (_) => setState(() => err = ''))),
            IconButton(onPressed: () => _step(step), icon: const Icon(Icons.add_circle_outline, color: kAc)),
          ]),
          if (units.isNotEmpty) ...[
            gap(6),
            drop(c, unit, {base: base == 'مل' ? 'ملليلتر' : 'جرام', for (final k in units.keys) k: '$k (${units[k]!.round()} $base)'}, (v) {
              setState(() {
                unit = v;
                ctl.text = v == base ? '100' : '1';
              });
            })
          ] else ...[
            gap(6),
            chipsWrap([
              for (final q in const [50, 100, 150, 200, 250])
                pill(c, '$q $base', qty == q.toDouble(), () {
                  ctl.text = '$q';
                  setState(() => err = '');
                })
            ])
          ],
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err, style: const TextStyle(color: kBad, fontSize: 12.5))),
          gap(10),
          Text('للكمية المختارة (${g.round()} $base):', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          gap(6),
          macroBox(c, f, g),
          gap(12),
          Row(children: [
            Expanded(child: drop(c, meal, {for (final m in meals) m: m}, (v) => setState(() => meal = v))),
            const SizedBox(width: 8),
            Expanded(
                child: btn(c, 'أضف لوجباتي', () {
              if (done || !_valid()) return;
              done = true;
              store.foods.add({'id': DateTime.now().millisecondsSinceEpoch, 'date': today(), 'meal': meal, 'n': f['n'], 'g': g, ...calcM(f, g)});
              store.touch();
              Navigator.pop(c);
            }, i: Icons.check))
          ]),
          gap(8),
          Row(children: [
            Expanded(
                child: btn(c, isFav ? 'إزالة من المفضلة' : 'مفضلة', () {
              final fav = store.db['fav'] as List;
              isFav ? fav.removeWhere((x) => x['n'] == f['n']) : fav.add(Map<String, dynamic>.from(f));
              store.touch();
              Navigator.pop(c);
            }, ghost: true, i: Icons.star_border)),
            const SizedBox(width: 8),
            Expanded(
                child: btn(c, 'للوصفة', () {
              if (done || !_valid()) return;
              done = true;
              (store.db['draft'] as List).add({'n': f['n'], 'g': g, ...calcM(f, g)});
              store.touch();
              Navigator.pop(c);
              store.go(2, n: 2);
            }, ghost: true, i: Icons.add))
          ]),
          if (f['gtin'] != null) ...[
            gap(8),
            btn(c, 'بلّغ عن بيانات خاطئة / صحّح', () async {
              final r = await editProduct(c, gtin: '${f['gtin']}', init: f, correction: true);
              if (r == null || !mounted) return;
              Navigator.pop(c);
              final h = widget.host;
              if (h != null && h.mounted) showFood(h, r);
            }, ghost: true, i: Icons.flag_outlined)
          ]
        ])));
  }
}

const fdcKey = String.fromEnvironment('FDC_KEY');

Future<dynamic> cachedGet(String key, String url, {bool Function(dynamic)? ok, Duration ttl = const Duration(days: 14)}) async {
  final k = 'cache:$key', tk = 'cache:$key:t';
  final s = store.sp.getString(k);
  final at = store.sp.getInt(tk) ?? 0;
  final fresh = DateTime.now().millisecondsSinceEpoch - at < ttl.inMilliseconds;
  if (s != null && fresh) {
    try {
      return jsonDecode(s);
    } catch (_) {}
  }
  try {
    final r = await http.get(Uri.parse(url), headers: ua).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    final d = jsonDecode(r.body);
    if (ok == null || ok(d)) {
      store.sp.setString(k, r.body);
      store.sp.setInt(tk, DateTime.now().millisecondsSinceEpoch);
    }
    return d;
  } catch (e) {
    // بلا إنترنت أو فشل الطلب: استخدم النسخة المخزنة القديمة إن وُجدت بدل الفشل
    if (s != null) {
      try {
        return jsonDecode(s);
      } catch (_) {}
    }
    rethrow;
  }
}

Map<String, dynamic>? usdaMap(dynamic f) {
  if (f is! Map) return null;
  double? g(List<int> ids) {
    for (final n in (f['foodNutrients'] as List? ?? [])) {
      if (n is Map && ids.contains(n['nutrientId']) && n['value'] is num) return (n['value'] as num).toDouble();
    }
    return null;
  }

  return {
    'n': '${f['description']}',
    'cat': 'USDA',
    'k': g([1008, 2047, 2048]),
    'p': g([1003]),
    'c': g([1005]),
    'f': g([1004]),
    'fi': g([1079]),
    'su': g([2000, 1063])
  };
}

class NutPage extends StatefulWidget {
  const NutPage({super.key});
  @override
  State<NutPage> createState() => _NS();
}

class _NS extends State<NutPage> {
  final fq = TextEditingController(), sn = TextEditingController(), rn = TextEditingController();
  final gw = TextEditingController(), gh = TextEditingController(), ga = TextEditingController();
  final mn = TextEditingController(), mk = TextEditingController(), mp = TextEditingController(), mc = TextEditingController(), mf = TextEditingController();
  String fcat = 'الكل', sex = '5', act = '1.55', goal = '0', msg = '', mealSel = mealNow();
  List<Map<String, dynamic>> off = [];
  bool loading = false, showOff = false;

  Future<void> offSearch({bool usda = false, bool fs = false}) async {
    final q = fq.text.trim();
    if (q.isEmpty) return;
    setState(() {
      loading = true;
      showOff = true;
    });
    try {
      if (fs) {
        off = await proxySearch(q);
      } else if (usda) {
        final d = await cachedGet('usda:$q', 'https://api.nal.usda.gov/fdc/v1/foods/search?query=${Uri.encodeComponent(q)}&pageSize=15&dataType=Foundation,SR%20Legacy&api_key=$fdcKey',
            ok: (x) => x is Map && x['foods'] is List);
        off = [for (final f in (d['foods'] as List? ?? [])) if (usdaMap(f) != null) usdaMap(f)!];
      } else {
        final d = await cachedGet('offs:$q', 'https://world.openfoodfacts.org/cgi/search.pl?search_simple=1&action=process&json=1&page_size=12&fields=product_name,brands,nutriments&search_terms=${Uri.encodeComponent(q)}',
            ok: (x) => x is Map && x['products'] is List && (x['products'] as List).isNotEmpty);
        off = [for (final p in (d['products'] as List? ?? [])) if (offMap(p) != null) offMap(p)!];
      }
    } catch (_) {
      off = [];
    }
    if (mounted) setState(() => loading = false);
  }

  void calcGoals() {
    final w = toNum(gw.text), h = toNum(gh.text), a = toNum(ga.text);
    if (w == null || h == null || a == null || w < 30 || w > 300 || h < 120 || h > 230 || a < 10 || a > 100) {
      setState(() => msg = 'راجع القيم: الوزن 30-300 كجم، الطول 120-230 سم، السن 10-100');
      return;
    }
    var gl = double.parse(goal);
    final note = StringBuffer();
    if (a < 18 && gl < 0) {
      gl = 0; // مرحلة نمو: لا نقص سعرات
      note.write('تحت 18 سنة: تم تثبيت الهدف على الثبات لأن جسمك لسه بينمو. ');
    }
    final t = (10 * w + 6.25 * h - 5 * a + double.parse(sex)) * double.parse(act);
    var k = ((t + gl) / 50).round() * 50;
    final floor = double.parse(sex) > 0 ? 1500 : 1200;
    if (k < floor) {
      k = floor;
      note.write('رفعنا الهدف للحد الأدنى الآمن ($floor). ');
    }
    final p = (w * 1.6).round(), f = (k * .25 / 9).round();
    store.db['goals'] = {'kcal': k, 'p': p, 'f': f, 'c': ((k - p * 4 - f * 9) / 4).round().clamp(0, 9999), 'w': (w * 35 / 250).round() * 250};
    store.touch();
    setState(() => msg = '${note}تقدير تقريبي مش احتياج دقيق: سعرات $k • بروتين $p جم • دهون $f جم (اتحفظوا). عدّلها حسب حالتك، ولو عندك حالة صحية استشر مختص.');
  }

  @override
  Widget build(BuildContext c) {
    return ListView(padding: const EdgeInsets.all(14), children: [
      hdr(c, 'التغذية'),
      segCtl(c, ['اليوم', 'الأطعمة', 'وصفاتي'], store.nseg, (i) => store.go(2, n: i)),
      if (store.nseg == 0) ..._today(c) else if (store.nseg == 1) ..._foods(c) else ..._rec(c)
    ]);
  }

  void _saveMeal(BuildContext c, String m, List items) {
    final sv = store.db['savedMeals'] as List;
    sv.add({
      'id': DateTime.now().millisecondsSinceEpoch,
      'name': '$m ${sv.length + 1}',
      'items': [for (final x in items) {'n': x['n'], 'g': x['g'], 'k': x['k'], 'p': x['p'], 'c': x['c'], 'f': x['f']}]
    });
    store.touch();
    ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اتحفظت في «وجباتي المحفوظة»')));
  }

  // إضافة وجبة محفوظة بنقرة واحدة، مع منع التسجيل المكرر بالخطأ خلال 5 ثوانٍ
  int _lastSavedAdd = 0;
  Widget _savedMeals(BuildContext c) {
    final sv = store.db['savedMeals'] as List;
    if (sv.isEmpty) return const SizedBox.shrink();
    return card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('وجباتي المحفوظة', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
      for (final m in sv.toList())
        Row(children: [
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('${m['name']} • ${(m['items'] as List).fold(0.0, (a, x) => a + num0(x['k'])).round()} kcal', style: TextStyle(color: c.tx)))),
          TextButton(
              onPressed: () {
                final now = DateTime.now().millisecondsSinceEpoch;
                if (now - _lastSavedAdd < 5000) {
                  ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('اتضافت لسه — استنى ثواني قبل ما تكررها')));
                  return;
                }
                _lastSavedAdd = now;
                var k = 0;
                for (final x in (m['items'] as List)) {
                  store.foods.add({'id': now + k, 'date': today(), 'meal': mealNow(), 'n': x['n'], 'g': x['g'], 'k': x['k'], 'p': x['p'], 'c': x['c'], 'f': x['f']});
                  k++;
                }
                store.touch();
                ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('اتضافت ${m['name']}')));
              },
              child: const Text('أضف')),
          IconButton(
              onPressed: () {
                sv.remove(m);
                store.touch();
              },
              icon: Icon(Icons.delete_outline, color: c.mu))
        ])
    ]));
  }

  List<Widget> _today(BuildContext c) {
    final t = today();
    final F = store.foods.where((x) => x['date'] == t).toList();
    double sm(String k) => F.fold(0.0, (a, x) => a + num0(x[k]));
    final g = store.goals;
    final sp = ((store.db['supp'] as Map)[t] ?? []) as List;
    final all = [...suppList, ...(store.db['xs'] as List).cast<String>()];
    final left = num0(g['kcal']) - sm('k'), water = store.waterToday();
    final sug = suggestFill(remK: left, remP: num0(g['p']) - sm('p'), n: 3);
    Widget macro(String name, String k, Color col, Color bg, int flex) => Expanded(
        flex: flex,
        child: Material(
            color: bg,
            child: InkWell(
                onTap: () => showMacroDetails(c, k),
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: c.tx)),
                      Text('${sm(k).round()}', style: TextStyle(fontFamily: kHead, fontSize: 26, height: 1.3, fontWeight: FontWeight.w700, color: k == 'p' && sm(k) > num0(g[k]) ? kBad : col)),
                      Text('من ${num0(g[k]).round()} جم', style: TextStyle(fontSize: 13, color: c.mu))
                    ])))));
    Widget head(String x) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Text(x, style: TextStyle(fontFamily: kHead, fontSize: 18, fontWeight: FontWeight.w700, color: c.tx)));
    Widget line(String x, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
            child: Row(children: [
              Expanded(child: Text(x, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.tx))),
              Icon(Icons.chevron_right, color: c.mu, size: 20)
            ])));
    return [
      Material(
          color: c.calBg,
          child: InkWell(
              onTap: () => showMacroDetails(c, 'k'),
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(children: [
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(left >= 0 ? 'سعرة متبقية' : 'سعرة فوق هدفك', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.tx)),
                      Text('أكلت ${sm('k').round()} من ${num0(g['kcal']).round()}', style: TextStyle(fontSize: 14, color: c.mu))
                    ])),
                    Text('${left.abs().round()}', style: TextStyle(fontFamily: kHead, fontSize: 38, height: 1.25, fontWeight: FontWeight.w700, color: left < 0 ? kBad : c.calFg))
                  ])))),
      IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        macro('بروتين', 'p', c.proFg, c.proBg, 7),
        macro('كارب', 'c', c.carbFg, c.c1, 5),
        macro('دهون', 'f', c.tx, c.c2, 5),
      ])),
      gap(12),
      row2(btn(c, 'أضف وجبة', () => store.go(2, n: 1)),
          btn(c, 'مسح باركود', () => Navigator.push(c, MaterialPageRoute(builder: (_) => ScanPage(c))), ghost: true)),
      gap(8),
      for (final m in meals) ...[
        Container(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              Expanded(child: Text(m, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.tx))),
              Text(F.any((x) => x['meal'] == m) ? '${F.where((x) => x['meal'] == m).fold(0.0, (a, x) => a + num0(x['k'])).round()} kcal' : 'لسه مفيش',
                  style: TextStyle(color: c.mu, fontSize: 14)),
              if (F.any((x) => x['meal'] == m))
                IconButton(tooltip: 'احفظ كوجبة', onPressed: () => _saveMeal(c, m, F.where((x) => x['meal'] == m).toList()), icon: Icon(Icons.bookmark_add_outlined, color: c.mu, size: 22))
            ])),
        for (final x in F.where((x) => x['meal'] == m))
          Row(children: [
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${x['n']}', style: TextStyle(color: c.tx)),
                      Text('${num0(x['g']) > 0 ? '${num0(x['g']).round()} جم • ' : ''}${num0(x['k']).round()} kcal • ب ${num0(x['p']).round()} • ك ${num0(x['c']).round()} • د ${num0(x['f']).round()}',
                          style: TextStyle(color: c.mu, fontSize: 13))
                    ]))),
            IconButton(
                tooltip: 'حذف',
                onPressed: () {
                  store.foods.remove(x);
                  store.touch();
                },
                icon: Icon(Icons.delete_outline, color: c.mu))
          ]),
        Divider(height: 1, color: c.ln),
      ],
      gap(12),
      Container(
          color: c.watBg,
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('مياه', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx))),
              Text('${water.round()} من ${num0(g['w']).round()} مل', style: TextStyle(color: c.watFg, fontWeight: FontWeight.w700))
            ]),
            gap(8),
            Row(children: [
              Expanded(child: btn(c, '250+', () => store.water(250), ghost: true)),
              const SizedBox(width: 8),
              Expanded(child: btn(c, '500+', () => store.water(500), ghost: true)),
              const SizedBox(width: 8),
              Expanded(child: btn(c, '250−', () => store.water(-250), ghost: true))
            ])
          ])),
      gap(12),
      _savedMeals(c),
      if (sug.isNotEmpty) ...[
        head('اقتراحات'),
        for (final s in sug)
          InkWell(
              onTap: () => showFood(c, {...s.f, 'g0': s.g.round()}),
              child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ln))),
                  child: Row(children: [
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${s.f['n']}', style: TextStyle(fontWeight: FontWeight.w600, color: c.tx)),
                      Text('${s.g.round()} جم • بروتين ${s.p.round()} جم', style: TextStyle(fontSize: 13, color: c.mu))
                    ])),
                    Text('${s.k.round()} سعرة', style: TextStyle(fontWeight: FontWeight.w700, color: c.calFg))
                  ]))),
      ],
      head('إضافة بطريقة تانية'),
      line('إضافة يدوية', () => _manual(c)),
      line('قراءة ملصق غذائي', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const LabelPage()))),
      gap(10),
      btn(c, 'انسخ أكل امبارح لليوم', () {
        final yd = iso(DateTime.now().subtract(const Duration(days: 1)));
        final Y = store.foods.where((x) => x['date'] == yd).toList();
        if (Y.isEmpty) {
          ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('مفيش أكل متسجل امبارح')));
          return;
        }
        var k = 0;
        final have = store.foods.where((x) => x['date'] == today()).map((x) => x['from']).toSet();
        for (final x in Y) {
          if (have.contains(x['id'])) continue; // اتنسخ قبل كده
          final m = Map<String, dynamic>.from(x as Map);
          m['from'] = x['id'];
          m['id'] = DateTime.now().millisecondsSinceEpoch + k;
          m['date'] = today();
          store.foods.add(m);
          k++;
        }
        if (k == 0) {
          ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('أكل امبارح منسوخ بالفعل النهاردة')));
          return;
        }
        store.touch();
        ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('اتنسخ $k صنف')));
      }, ghost: true, i: Icons.content_copy),
      h2(c, 'المكملات'),
      card(c, Column(children: [
        chipsWrap([
          for (var i = 0; i < all.length; i++)
            pill(c, all[i], sp.contains(all[i]), () {
              final m = store.db['supp'] as Map;
              final l = (m[t] ?? <dynamic>[]) as List;
              if (l.contains(all[i])) {
                l.remove(all[i]);
              } else {
                l.add(all[i]);
              }
              m[t] = l;
              store.touch();
            })
        ]),
        gap(8),
        Row(children: [
          Expanded(child: field(c, sn, 'مكمل آخر')),
          const SizedBox(width: 8),
          SizedBox(
              width: 70,
              child: btn(c, '+', () {
                final v = sn.text.trim();
                if (v.isNotEmpty) {
                  (store.db['xs'] as List).add(v);
                  sn.clear();
                  store.touch();
                }
              }))
        ])
      ])),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        maintainState: true,
        title: Text('احسب أهدافك', style: TextStyle(color: c.tx, fontWeight: FontWeight.w700)),
        subtitle: Text('الوزن، الطول، السن والنشاط', style: TextStyle(color: c.mu, fontSize: 13)),
        children: [
        row2(field(c, gw, 'الوزن كجم', nm: true), field(c, gh, 'الطول سم', nm: true)),
        gap(8),
        row2(field(c, ga, 'السن', nm: true), drop(c, sex, {'5': 'ذكر', '-161': 'أنثى'}, (v) => setState(() => sex = v))),
        gap(8),
        row2(drop(c, act, {'1.2': 'قليل الحركة', '1.375': 'تمرين 1-3 أيام', '1.55': 'تمرين 3-5 أيام', '1.725': 'تمرين 6-7 أيام'}, (v) => setState(() => act = v)),
            drop(c, goal, {'0': 'ثبات', '-250': 'نقص بسيط (-250)', '250': 'زيادة بسيطة (+250)'}, (v) => setState(() => goal = v))),
        gap(8),
        btn(c, 'احسب واحفظ', calcGoals),
        if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg, style: TextStyle(color: c.mu, fontSize: 13)))
      ]),
    ];
  }

  void _manual(BuildContext c) {
    showModalBottomSheet(
        context: c,
        isScrollControlled: true,
        backgroundColor: c.bg,
        builder: (_) => Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              field(c, mn, 'اسم الأكلة'),
              gap(8),
              row2(field(c, mk, 'سعرات', nm: true), field(c, mp, 'بروتين جم', nm: true)),
              gap(8),
              row2(field(c, mc, 'كارب جم', nm: true), field(c, mf, 'دهون جم', nm: true)),
              gap(10),
              btn(c, 'أضف', () {
                store.foods.add({'id': DateTime.now().millisecondsSinceEpoch, 'date': today(), 'meal': mealNow(), 'n': mn.text.trim().isEmpty ? 'وجبة' : mn.text.trim(), 'g': 0.0,
                  'k': double.tryParse(mk.text) ?? 0.0, 'p': double.tryParse(mp.text) ?? 0.0, 'c': double.tryParse(mc.text) ?? 0.0, 'f': double.tryParse(mf.text) ?? 0.0});
                for (final x in [mn, mk, mp, mc, mf]) {
                  x.clear();
                }
                store.touch();
                Navigator.pop(c);
              }, i: Icons.check)
            ])));
  }

  // آخر الأطعمة المسجلة (بدون تكرار) مع إعادة حساب القيم لكل 100 جم من الكمية المسجلة
  List<Map<String, dynamic>> _recentFoods() {
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final x in store.foods.reversed) {
      final n = '${x['n']}', gg = num0(x['g']);
      if (gg <= 0 || !seen.add(n)) continue;
      final local = FOODS.where((f) => f['n'] == n);
      if (local.isNotEmpty) {
        out.add({...local.first, 'g0': gg.round()});
      } else {
        out.add({'n': n, 'cat': 'سجلّك', 'src': 'من تسجيلاتك السابقة', 'k': num0(x['k']) * 100 / gg, 'p': num0(x['p']) * 100 / gg, 'c': num0(x['c']) * 100 / gg, 'f': num0(x['f']) * 100 / gg, 'g0': gg.round()});
      }
      if (out.length >= 8) break;
    }
    return out;
  }

  List<Widget> _foods(BuildContext c) {
    final q = fq.text.trim();
    final L = searchFoods(q, cat: fcat);
    final recent = _recentFoods();
    return [
      field(c, fq, 'ابحث بالعربي أو English (تفاح، chicken، عيش...)', on: (_) => setState(() => showOff = false)),
      if (q.isEmpty && !showOff && recent.isNotEmpty) ...[
        h2(c, 'آخر ما سجّلته'),
        chipsWrap([for (final r in recent) pill(c, '${r['n']}', false, () => showFood(c, r))]),
      ],
      gap(8),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [for (final x in foodCats) Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, x, x == fcat, () => setState(() => fcat = x)))])),
      gap(8),
      if (showOff && loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
      if (showOff && !loading && off.isEmpty) Text('مفيش نتائج أو تعذّر الاتصال', style: TextStyle(color: c.mu)),
      if (!showOff && q.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(L.isEmpty ? 'مفيش نتيجة محلية — جرّب البحث أونلاين بالزر تحت' : '${L.length} نتيجة محلية', style: TextStyle(color: c.mu, fontSize: 12.5))),
      for (final f in (showOff ? off : L))
        itemRow(c, '${f['n']}', '${f['cat']} • لكل 100 جم', ['${fmt((f['k'] as num?)?.toDouble(), '—')} سعرة', 'بروتين ${fmt((f['p'] as num?)?.toDouble(), '—')}'], () => showFood(c, f)),
      gap(6),
      btn(c, 'إضافة أطعمة بالجملة (لصق نص)', () => Navigator.push(c, MaterialPageRoute(builder: (_) => const BulkAddPage())), ghost: true, i: Icons.playlist_add),
      gap(8),
      btn(c, 'ابحث في Open Food Facts', () => offSearch(), ghost: true, i: Icons.search),
      if (proxyUrl.isNotEmpty) ...[gap(8), btn(c, 'ابحث في FatSecret (بالاسم)', () => offSearch(fs: true), ghost: true, i: Icons.public)],
      if (fdcKey.isNotEmpty) ...[gap(8), btn(c, 'ابحث في USDA (اكتب بالإنجليزي)', () => offSearch(usda: true), ghost: true, i: Icons.public)]
    ];
  }

  List<Widget> _rec(BuildContext c) {
    final D = (store.db['draft'] as List);
    double s(String k) => D.fold(0.0, (a, x) => a + num0(x[k]));
    final favs = (store.db['fav'] as List);
    return [
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('منشئ الوصفات', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        Text('أضف مكونات من «الأطعمة» بزر «للوصفة»، ثم احفظ أو سجّل الوجبة كاملة.', style: TextStyle(color: c.mu, fontSize: 13)),
        if (D.isEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('لسه مفيش مكونات', style: TextStyle(color: c.mu))),
        for (final x in D)
          Row(children: [
            Expanded(child: Text('${x['n']} — ${num0(x['g']).round()} جم • ${num0(x['k']).round()} kcal', style: TextStyle(color: c.tx))),
            IconButton(
                onPressed: () {
                  D.remove(x);
                  store.touch();
                },
                icon: Icon(Icons.delete_outline, color: c.mu))
          ]),
        if (D.isNotEmpty) ...[
          gap(8),
          Text('الإجمالي: ${s('k').round()} kcal • بروتين ${s('p').round()} • كارب ${s('c').round()} • دهون ${s('f').round()}', style: TextStyle(color: c.tx)),
          gap(8),
          field(c, rn, 'اسم الوصفة'),
          gap(8),
          row2(btn(c, 'احفظ كمفضلة', () => _saveRec(false), ghost: true), btn(c, 'سجّل الآن', () => _saveRec(true)))
        ]
      ])),
      h2(c, 'وجباتي المفضلة'),
      if (favs.isEmpty) Text('اضغط «مفضلة» داخل أي طعام لحفظه هنا.', style: TextStyle(color: c.mu)),
      for (final f in favs) itemRow(c, '${f['n']}', '${f['cat'] ?? 'مضاف'} • لكل 100 جم', ['${fmt((f['k'] as num?)?.toDouble(), '—')} kcal'], () => showFood(c, Map<String, dynamic>.from(f as Map)), i: Icons.star)
    ];
  }

  void _saveRec(bool log) {
    final D = store.db['draft'] as List;
    final G = D.fold(0.0, (a, x) => a + num0(x['g']));
    double s(String k) => D.fold(0.0, (a, x) => a + num0(x[k]));
    final n = rn.text.trim().isEmpty ? 'وصفتي' : rn.text.trim();
    if (log) {
      store.foods.add({'id': DateTime.now().millisecondsSinceEpoch, 'date': today(), 'meal': mealNow(), 'n': n, 'g': G, 'k': s('k'), 'p': s('p'), 'c': s('c'), 'f': s('f')});
    } else {
      final d = G == 0 ? 1.0 : G;
      (store.db['fav'] as List).add({'n': n, 'cat': 'وصفتي', 'k': s('k') * 100 / d, 'p': s('p') * 100 / d, 'c': s('c') * 100 / d, 'f': s('f') * 100 / d, 'g0': G.round()});
    }
    store.db['draft'] = [];
    rn.clear();
    store.touch();
  }
}
