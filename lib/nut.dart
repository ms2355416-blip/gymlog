import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'data.dart';
import 'store.dart';
import 'ui.dart';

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
  ]);
}

void showFood(BuildContext c, Map<String, dynamic> f) {
  showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => FoodSheet(f));
}

class FoodSheet extends StatefulWidget {
  final Map<String, dynamic> f;
  const FoodSheet(this.f, {super.key});
  @override
  State<FoodSheet> createState() => _FS();
}

class _FS extends State<FoodSheet> {
  late final TextEditingController ctl = TextEditingController(text: '${widget.f['g0'] ?? 100}');
  String meal = mealNow();
  double get g => double.tryParse(ctl.text) ?? 0;

  @override
  Widget build(BuildContext c) {
    final f = widget.f;
    final isFav = (store.db['fav'] as List).any((x) => x['n'] == f['n']);
    return Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text('${f['n']}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c.tx))),
            IconButton(onPressed: () => Navigator.pop(c), icon: Icon(Icons.close, color: c.mu))
          ]),
          Text('${f['cat'] ?? 'مضاف'} • القيم لكل 100 جم (تقريبية)', style: TextStyle(color: c.mu, fontSize: 13)),
          gap(10),
          macroBox(c, f, 100),
          h2(c, 'الكمية بالجرام'),
          field(c, ctl, 'جرام', nm: true, on: (_) => setState(() {})),
          gap(10),
          Text('للكمية المختارة:', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
          gap(6),
          macroBox(c, f, g),
          gap(12),
          Row(children: [
            Expanded(child: drop(c, meal, {for (final m in meals) m: m}, (v) => setState(() => meal = v))),
            const SizedBox(width: 8),
            Expanded(
                child: btn(c, 'أضف لوجباتي', () {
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
              (store.db['draft'] as List).add({'n': f['n'], 'g': g, ...calcM(f, g)});
              store.touch();
              Navigator.pop(c);
              store.go(2, n: 2);
            }, ghost: true, i: Icons.add))
          ])
        ])));
  }
}

class ScanPage extends StatefulWidget {
  final BuildContext parent;
  const ScanPage(this.parent, {super.key});
  @override
  State<ScanPage> createState() => _SP();
}

class _SP extends State<ScanPage> {
  final man = TextEditingController();
  bool busy = false;
  String msg = 'وجّه الكاميرا للباركود';

  Future<void> find(String code) async {
    if (busy || code.isEmpty) return;
    setState(() {
      busy = true;
      msg = 'جاري البحث عن $code...';
    });
    try {
      final r = await http.get(
          Uri.parse('https://world.openfoodfacts.org/api/v3/product/${Uri.encodeComponent(code)}.json?fields=product_name,brands,nutriments'),
          headers: ua);
      final d = jsonDecode(r.body);
      final f = d is Map ? offMap(d['product']) : null;
      if (f == null) {
        setState(() {
          busy = false;
          msg = 'المنتج غير موجود في Open Food Facts. جرّب الإضافة اليدوية.';
        });
        return;
      }
      if (!mounted) return;
      Navigator.pop(context);
      if (widget.parent.mounted) showFood(widget.parent, f);
    } catch (_) {
      setState(() {
        busy = false;
        msg = 'تعذّر الاتصال بالإنترنت';
      });
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const Text('مسح الباركود')),
      body: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                    height: 300,
                    child: MobileScanner(onDetect: (cap) {
                      if (cap.barcodes.isNotEmpty) {
                        final v = cap.barcodes.first.rawValue;
                        if (v != null) find(v);
                      }
                    }))),
            gap(10),
            Text(msg, style: TextStyle(color: c.mu)),
            gap(10),
            Row(children: [
              Expanded(child: field(c, man, 'أو اكتب رقم الباركود', nm: true)),
              const SizedBox(width: 8),
              SizedBox(width: 90, child: btn(c, 'بحث', () => find(man.text.trim())))
            ])
          ])));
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
  String fcat = 'الكل', sex = '5', act = '1.55', goal = '300', msg = '', mealSel = mealNow();
  List<Map<String, dynamic>> off = [];
  bool loading = false, showOff = false;

  Future<void> offSearch() async {
    final q = fq.text.trim();
    if (q.isEmpty) return;
    setState(() {
      loading = true;
      showOff = true;
    });
    try {
      final r = await http.get(
          Uri.parse('https://world.openfoodfacts.org/cgi/search.pl?search_simple=1&action=process&json=1&page_size=12&fields=product_name,brands,nutriments&search_terms=${Uri.encodeComponent(q)}'),
          headers: ua);
      final d = jsonDecode(r.body);
      off = [for (final p in (d['products'] as List? ?? [])) if (offMap(p) != null) offMap(p)!];
    } catch (_) {
      off = [];
    }
    if (mounted) setState(() => loading = false);
  }

  void calcGoals() {
    final w = double.tryParse(gw.text), h = double.tryParse(gh.text), a = double.tryParse(ga.text);
    if (w == null || h == null || a == null) return;
    final t = (10 * w + 6.25 * h - 5 * a + double.parse(sex)) * double.parse(act);
    final k = ((t + double.parse(goal)) / 50).round() * 50;
    final p = (w * 1.8).round(), f = (k * .25 / 9).round();
    store.db['goals'] = {'kcal': k, 'p': p, 'f': f, 'c': ((k - p * 4 - f * 9) / 4).round().clamp(0, 9999), 'w': (w * 35 / 250).round() * 250};
    store.touch();
    setState(() => msg = 'سعراتك $k • بروتين $p جم • دهون $f جم (اتحفظوا)');
  }

  @override
  Widget build(BuildContext c) {
    return ListView(padding: const EdgeInsets.all(14), children: [
      hdr(c, 'التغذية'),
      segCtl(c, ['اليوم', 'الأطعمة', 'وصفاتي'], store.nseg, (i) => store.go(2, n: i)),
      if (store.nseg == 0) ..._today(c) else if (store.nseg == 1) ..._foods(c) else ..._rec(c)
    ]);
  }

  List<Widget> _today(BuildContext c) {
    final t = today();
    final F = store.foods.where((x) => x['date'] == t).toList();
    double sm(String k) => F.fold(0.0, (a, x) => a + num0(x[k]));
    final g = store.goals;
    final sp = ((store.db['supp'] as Map)[t] ?? []) as List;
    final all = [...suppList, ...(store.db['xs'] as List).cast<String>()];
    return [
      card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('إجمالي اليوم', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
        gap(10),
        progBar(c, 'السعرات', sm('k'), num0(g['kcal']), 'kcal'),
        progBar(c, 'البروتين', sm('p'), num0(g['p']), 'جم'),
        Text('كارب ${sm('c').round()} جم • دهون ${sm('f').round()} جم', style: TextStyle(color: c.mu))
      ])),
      row2(tile(c, Icons.qr_code_scanner, 'مسح باركود', () => Navigator.push(c, MaterialPageRoute(builder: (_) => ScanPage(c)))),
          tile(c, Icons.edit, 'إضافة يدوية', () => _manual(c))),
      gap(12),
      for (final m in meals)
        card(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(m, style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
            Text('${F.where((x) => x['meal'] == m).fold(0.0, (a, x) => a + num0(x['k'])).round()} kcal', style: TextStyle(color: c.mu))
          ]),
          if (F.where((x) => x['meal'] == m).isEmpty) Text('لسه مفيش', style: TextStyle(color: c.mu, fontSize: 13)),
          for (final x in F.where((x) => x['meal'] == m))
            Row(children: [
              Expanded(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${x['n']}', style: TextStyle(color: c.tx)),
                        Text('${num0(x['g']) > 0 ? '${num0(x['g']).round()} جم • ' : ''}${num0(x['k']).round()} kcal • ب ${num0(x['p']).round()} • ك ${num0(x['c']).round()} • د ${num0(x['f']).round()}',
                            style: TextStyle(color: c.mu, fontSize: 12))
                      ]))),
              IconButton(
                  onPressed: () {
                    store.foods.remove(x);
                    store.touch();
                  },
                  icon: Icon(Icons.delete_outline, color: c.mu))
            ])
        ])),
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
      h2(c, 'المياه'),
      card(c, Column(children: [
        progBar(c, 'المياه', store.waterToday(), num0(g['w']), 'مل'),
        Row(children: [
          Expanded(child: btn(c, '+250', () => store.water(250), ghost: true)),
          const SizedBox(width: 8),
          Expanded(child: btn(c, '+500', () => store.water(500), ghost: true)),
          const SizedBox(width: 8),
          Expanded(child: btn(c, '−', () => store.water(-250), ghost: true))
        ])
      ])),
      h2(c, 'احسب أهدافك'),
      card(c, Column(children: [
        row2(field(c, gw, 'الوزن كجم', nm: true), field(c, gh, 'الطول سم', nm: true)),
        gap(8),
        row2(field(c, ga, 'السن', nm: true), drop(c, sex, {'5': 'ذكر', '-161': 'أنثى'}, (v) => setState(() => sex = v))),
        gap(8),
        row2(drop(c, act, {'1.2': 'قليل الحركة', '1.375': 'تمرين 1-3 أيام', '1.55': 'تمرين 3-5 أيام', '1.725': 'تمرين 6-7 أيام'}, (v) => setState(() => act = v)),
            drop(c, goal, {'-400': 'تنشيف', '0': 'ثبات', '300': 'تضخيم'}, (v) => setState(() => goal = v))),
        gap(8),
        btn(c, 'احسب واحفظ', calcGoals),
        if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg, style: TextStyle(color: c.mu, fontSize: 13)))
      ]))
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

  List<Widget> _foods(BuildContext c) {
    final q = fq.text.trim();
    final L = FOODS.where((f) => (q.isEmpty || (f['n'] as String).contains(q)) && (fcat == 'الكل' || f['cat'] == fcat)).toList();
    return [
      field(c, fq, 'ابحث عن طعام (تفاح، فراخ، عيش...)', on: (_) => setState(() => showOff = false)),
      gap(8),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [for (final x in foodCats) Padding(padding: const EdgeInsets.only(left: 6), child: pill(c, x, x == fcat, () => setState(() => fcat = x)))])),
      gap(8),
      if (showOff && loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
      if (showOff && !loading && off.isEmpty) Text('مفيش نتائج أو تعذّر الاتصال', style: TextStyle(color: c.mu)),
      for (final f in (showOff ? off : L))
        itemRow(c, '${f['n']}', '${f['cat']} • لكل 100 جم', ['${fmt((f['k'] as num?)?.toDouble(), '—')} kcal', 'ب ${fmt((f['p'] as num?)?.toDouble(), '—')}'], () => showFood(c, f), i: Icons.restaurant),
      gap(6),
      btn(c, 'ابحث في Open Food Facts', offSearch, ghost: true, i: Icons.search)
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
