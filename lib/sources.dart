import 'dart:convert';
import 'package:http/http.dart' as http;
import 'foodsearch.dart' show normAr;
import 'store.dart';
import 'nut.dart' show cachedGet, ua, fdcKey;

/// عنوان الـ Proxy الاختياري (يُمرَّر وقت البناء: --dart-define=PROXY_URL=https://...).
/// لا توجد أي مفاتيح داخل التطبيق؛ مفاتيح FatSecret تعيش على السيرفر فقط.
const proxyUrl = String.fromEnvironment('PROXY_URL');
const proxyToken = String.fromEnvironment('PROXY_TOKEN');

// ---------- GTIN ----------
bool _gtinChecksum(String d) {
  var s = 0;
  for (var i = 0; i < d.length - 1; i++) {
    final dg = int.parse(d[d.length - 2 - i]);
    s += dg * (i.isEven ? 3 : 1);
  }
  return (10 - s % 10) % 10 == int.parse(d[d.length - 1]);
}

/// يتحقق من رقم الباركود (EAN-8 / UPC-A / EAN-13 / GTIN-14 مع رقم المراجعة).
/// يعيد الرقم موحّدًا (UPC-A يتحول إلى EAN-13) أو null لو غير صالح.
String? gtinNorm(String raw) {
  final d = normAr(raw).replaceAll(RegExp(r'[^0-9]'), '');
  if (![8, 12, 13, 14].contains(d.length)) return null;
  if (!_gtinChecksum(d)) return null;
  return d.length == 12 ? '0$d' : d;
}

// ---------- نتيجة البحث ----------
/// status: found | partial (موجود بلا قيم غذائية) | notfound | error | skip
class Lookup {
  final String status, src;
  final Map<String, dynamic>? food;
  const Lookup(this.status, [this.food, this.src = '']);
}

abstract class FoodSource {
  String get name;
  Future<Lookup> lookup(String gtin);
}

// ---------- المنتجات المحفوظة محليًا ----------
Map get productsDb => store.db['products'] as Map;

void saveProduct(String gtin, Map<String, dynamic> food) {
  final db = productsDb;
  db[gtin] = {...food, 'gtin': gtin, 'ts': DateTime.now().millisecondsSinceEpoch};
  if (db.length > 300) {
    // حد أقصى للحجم: احذف الأقدم من المنتجات غير المعدّلة يدويًا
    final keys = db.keys.where((k) => (db[k] as Map)['user'] != true).toList()
      ..sort((a, b) => num0((db[a] as Map)['ts']).compareTo(num0((db[b] as Map)['ts'])));
    for (final k in keys.take(db.length - 300)) {
      db.remove(k);
    }
  }
  store.touch();
}

class LocalSource implements FoodSource {
  @override
  String get name => 'بياناتك المحفوظة';
  @override
  Future<Lookup> lookup(String gtin) async {
    final p = productsDb[gtin];
    if (p is Map) return Lookup('found', Map<String, dynamic>.from(p), name);
    return const Lookup('notfound');
  }
}

// ---------- Open Food Facts ----------
double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v.replaceAll(',', '.')) : null);

Map<String, dynamic> offFood(Map p, String gtin) {
  final nu = (p['nutriments'] is Map) ? p['nutriments'] as Map : {};
  double? g(String k) => _num(nu[k]);
  final derived = <String>[];
  var kcal = g('energy-kcal_100g');
  if (kcal == null && g('energy_100g') != null) {
    kcal = g('energy_100g')! / 4.184; // OFF يخزن energy بالكيلوجول
    derived.add('k');
  }
  var na = g('sodium_100g') == null ? null : g('sodium_100g')! * 1000; // جم -> مغ
  final salt = g('salt_100g');
  if (na == null && salt != null) {
    na = salt / 2.5 * 1000;
    derived.add('na');
  }
  final brand = '${p['brands'] ?? ''}'.split(',').first.trim();
  final nm = '${p['product_name_ar'] ?? ''}'.trim().isNotEmpty ? '${p['product_name_ar']}'.trim() : '${p['product_name'] ?? ''}'.trim();
  final qtxt = '${p['quantity'] ?? ''}'.toLowerCase();
  final liquid = qtxt.contains('ml') || qtxt.contains('مل') || RegExp(r'\d\s*l\b').hasMatch(qtxt) || qtxt.contains('cl');
  final units = <String, double>{};
  final sv = _num(p['serving_quantity']), pk = _num(p['product_quantity']);
  if (sv != null && sv > 0) units['حصة'] = sv;
  if (pk != null && pk > 0) units['العبوة كاملة'] = pk;
  final hasN = [kcal, g('proteins_100g'), g('carbohydrates_100g'), g('fat_100g')].any((x) => x != null);
  return {
    'n': nm.isEmpty ? '' : (brand.isEmpty || nm.toLowerCase().contains(brand.toLowerCase()) ? nm : '$nm — $brand'),
    'cat': 'Open Food Facts',
    'src': 'Open Food Facts',
    'gtin': gtin,
    'k': kcal,
    'p': g('proteins_100g'),
    'c': g('carbohydrates_100g'),
    'f': g('fat_100g'),
    'fi': g('fiber_100g'),
    'su': g('sugars_100g'),
    'sat': g('saturated-fat_100g'),
    'trans': g('trans-fat_100g'),
    'na': na,
    'salt': salt,
    'units': units,
    if (liquid) 'ul': 'مل',
    'img': '${p['image_front_small_url'] ?? ''}',
    'qty': '${p['quantity'] ?? ''}',
    'derived': derived,
    'nonutr': !hasN,
  };
}

class OffSource implements FoodSource {
  @override
  String get name => 'Open Food Facts';
  @override
  Future<Lookup> lookup(String gtin) async {
    try {
      final d = await cachedGet(
          'off3:$gtin',
          'https://world.openfoodfacts.org/api/v3/product/$gtin.json?fields=code,product_name,product_name_ar,brands,quantity,product_quantity,serving_size,serving_quantity,nutriments,image_front_small_url',
          ok: (x) => x is Map && x['product'] is Map);
      final p = d is Map ? d['product'] : null;
      if (p is! Map) return const Lookup('notfound');
      String z(String s) => s.replaceFirst(RegExp(r'^0+'), '');
      // لا نعرض منتجًا إلا إذا طابق رقمه الباركود المطلوب
      if (z('${p['code'] ?? d['code'] ?? gtin}') != z(gtin)) return const Lookup('notfound');
      final f = offFood(p, gtin);
      if (f['nonutr'] == true) return Lookup('partial', f, name);
      return Lookup('found', f, name);
    } catch (e) {
      if ('$e'.contains('HTTP 404')) return const Lookup('notfound');
      return const Lookup('error');
    }
  }
}

// ---------- Proxy (FatSecret وغيره) ----------
// FatSecret: مسح الباركود (food.find_id_for_barcode) يحتاج خطة Premier، لذلك الـ Proxy
// يرد 501 على /barcode في الخطة الأساسية ويتم تجاوز هذا المصدر دون خطأ.
class ProxySource implements FoodSource {
  @override
  String get name => 'FatSecret';
  static bool _unsupported = false;
  @override
  Future<Lookup> lookup(String gtin) async {
    if (proxyUrl.isEmpty || _unsupported) return const Lookup('skip');
    try {
      final r = await http.get(Uri.parse('$proxyUrl/barcode?code=$gtin'), headers: {...ua, if (proxyToken.isNotEmpty) 'x-app-token': proxyToken}).timeout(const Duration(seconds: 10));
      if (r.statusCode == 501) {
        _unsupported = true;
        return const Lookup('skip');
      }
      if (r.statusCode == 404) return const Lookup('notfound');
      if (r.statusCode != 200) return const Lookup('error');
      final j = jsonDecode(r.body);
      if (j is! Map || j['food'] is! Map) return const Lookup('notfound');
      return Lookup('found', {...Map<String, dynamic>.from(j['food'] as Map), 'gtin': gtin, 'src': name}, name);
    } catch (_) {
      return const Lookup('error');
    }
  }
}

/// بحث بالاسم عبر الـ Proxy (FatSecret): نتائج مرتبطة بالاسم فقط وليست مطابقة باركود،
/// وتقبل فقط القيم المعلنة لكل 100 جم/مل حتى لا تختلط الوحدات.
Future<List<Map<String, dynamic>>> proxySearch(String q) async {
  if (proxyUrl.isEmpty) return [];
  final r = await http.get(Uri.parse('$proxyUrl/search?q=${Uri.encodeComponent(q)}'), headers: {...ua, if (proxyToken.isNotEmpty) 'x-app-token': proxyToken}).timeout(const Duration(seconds: 12));
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  final j = jsonDecode(r.body);
  final l = (j is Map && j['foods'] is List) ? j['foods'] as List : [];
  return [
    for (final x in l)
      if (x is Map && x['n'] != null) {...Map<String, dynamic>.from(x), 'cat': 'FatSecret', 'src': 'FatSecret (بحث بالاسم)'}
  ];
}

// ---------- USDA Branded Foods (بحث بالباركود عبر GTIN، نفس مفتاح FDC_KEY المجاني) ----------
// القيم في نتائج البحث لكل 100 جم. بنقبل المنتج فقط لو gtinUpc مطابق للباركود المطلوب.
class UsdaBrandedSource implements FoodSource {
  @override
  String get name => 'USDA (منتجات تجارية)';
  @override
  Future<Lookup> lookup(String gtin) async {
    if (fdcKey.isEmpty) return const Lookup('skip');
    try {
      final d = await cachedGet('usdab:$gtin', 'https://api.nal.usda.gov/fdc/v1/foods/search?query=$gtin&dataType=Branded&pageSize=5&api_key=$fdcKey', ok: (x) => x is Map);
      final l = (d is Map && d['foods'] is List) ? d['foods'] as List : [];
      String z(String s) => s.replaceFirst(RegExp(r'^0+'), '');
      for (final x in l) {
        if (x is! Map || z('${x['gtinUpc'] ?? ''}') != z(gtin)) continue;
        final nu = <String, double>{};
        for (final n in (x['foodNutrients'] is List ? x['foodNutrients'] as List : [])) {
          if (n is Map && _num(n['value']) != null) nu['${n['nutrientNumber']}'] = _num(n['value'])!;
        }
        final brand = '${x['brandOwner'] ?? x['brandName'] ?? ''}'.trim();
        final nm = '${x['description'] ?? ''}'.trim();
        final f = <String, dynamic>{
          'n': nm.isEmpty ? '' : (brand.isEmpty ? nm : '$nm — $brand'),
          'cat': 'USDA', 'src': 'USDA FoodData Central (Branded)', 'gtin': gtin,
          'k': nu['208'], 'p': nu['203'], 'c': nu['205'], 'f': nu['204'], 'fi': nu['291'], 'su': nu['269'],
          'units': <String, double>{}, 'derived': <String>[], 'nonutr': ![nu['208'], nu['203'], nu['205'], nu['204']].any((v) => v != null),
        };
        return Lookup(f['nonutr'] == true ? 'partial' : 'found', f, name);
      }
      return const Lookup('notfound');
    } catch (e) {
      return '$e'.contains('HTTP 404') ? const Lookup('notfound') : const Lookup('error');
    }
  }
}

// ---------- Edamam Food Database (باركود UPC/EAN) ----------
// المفاتيح تتمرر وقت البناء: --dart-define=EDAMAM_ID=... --dart-define=EDAMAM_KEY=...
// تنبيه: أي مفتاح داخل التطبيق ممكن يُستخرج منه. استخدم الخطة المجانية فقط.
const edamamId = String.fromEnvironment('EDAMAM_ID');
const edamamKey = String.fromEnvironment('EDAMAM_KEY');

class EdamamSource implements FoodSource {
  @override
  String get name => 'Edamam';
  @override
  Future<Lookup> lookup(String gtin) async {
    if (edamamId.isEmpty || edamamKey.isEmpty) return const Lookup('skip');
    try {
      final d = await cachedGet('edm:$gtin', 'https://api.edamam.com/api/food-database/v2/parser?app_id=$edamamId&app_key=$edamamKey&upc=$gtin', ok: (x) => x is Map);
      final h = (d is Map && d['hints'] is List) ? d['hints'] as List : [];
      if (h.isEmpty || h.first is! Map || (h.first as Map)['food'] is! Map) return const Lookup('notfound');
      final fd = (h.first as Map)['food'] as Map;
      final nu = fd['nutrients'] is Map ? fd['nutrients'] as Map : {};
      final brand = '${fd['brand'] ?? ''}'.trim(), nm = '${fd['label'] ?? ''}'.trim();
      final f = <String, dynamic>{
        'n': nm.isEmpty ? '' : (brand.isEmpty ? nm : '$nm — $brand'),
        'cat': 'Edamam', 'src': 'Edamam Food Database', 'gtin': gtin,
        'k': _num(nu['ENERC_KCAL']), 'p': _num(nu['PROCNT']), 'c': _num(nu['CHOCDF']), 'f': _num(nu['FAT']), 'fi': _num(nu['FIBTG']),
        'img': '${fd['image'] ?? ''}', 'units': <String, double>{}, 'derived': <String>[],
        'nonutr': ![nu['ENERC_KCAL'], nu['PROCNT'], nu['CHOCDF'], nu['FAT']].any((v) => v != null),
      };
      return Lookup(f['nonutr'] == true ? 'partial' : 'found', f, name);
    } catch (e) {
      return '$e'.contains('HTTP 404') ? const Lookup('notfound') : const Lookup('error');
    }
  }
}

final List<FoodSource> barcodeSources = [LocalSource(), OffSource(), UsdaBrandedSource(), EdamamSource(), ProxySource()];

/// يمر على المصادر بالترتيب: محلي ← Open Food Facts ← USDA ← Edamam ← FatSecret. المصدر اللي مفتاحه مش موجود بيتجاوز.
/// يعيد أول نتيجة "found"؛ وإلا partial إن وُجد؛ وإلا error لو فشل أي مصدر بسبب الشبكة؛ وإلا notfound.
Future<Lookup> resolveBarcode(String gtin, {void Function(String)? onStep}) async {
  Lookup? partial;
  var err = false;
  for (final s in barcodeSources) {
    onStep?.call('جاري البحث في ${s.name}...');
    final r = await s.lookup(gtin);
    if (r.status == 'found') {
      if (s is! LocalSource && r.food != null) saveProduct(gtin, r.food!);
      return r;
    }
    if (r.status == 'partial') partial ??= r;
    if (r.status == 'error') err = true;
  }
  if (partial != null) return partial;
  return Lookup(err ? 'error' : 'notfound');
}
