import 'store.dart';

/// توحيد النص العربي/الإنجليزي للبحث: إزالة التشكيل والتطويل وتوحيد الهمزات والياء والتاء المربوطة.
String normAr(String s) {
  var t = s.toLowerCase();
  const ind = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ind[i], '$i');
  }
  t = t
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ء', '')
      .replaceAll(RegExp(r'[^\u0621-\u064Aa-z0-9 ]'), ' ');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// تحويل نص رقمي (يدعم الأرقام العربية والفاصلة) إلى رقم. null إذا لم يكن رقمًا.
double? toNum(String s) {
  var t = s.trim().replaceAll('٫', '.').replaceAll(',', '.');
  const ind = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ind[i], '$i');
  }
  return double.tryParse(t);
}

String _stripAl(String w) => (w.length > 3 && w.startsWith('ال')) ? w.substring(2) : w;

// مجموعات مرادفات (عربي مصري/فصيح/إنجليزي). تُستخدم لتوسيع الاستعلام فقط،
// ولا تُنسب أسماء إنجليزية لأطعمة بعينها.
const List<List<String>> _syn = [
  ['فراخ', 'دجاج', 'chicken'],
  ['لحم', 'لحمه', 'meat'],
  ['بقري', 'كندوز', 'beef'],
  ['ضاني', 'خروف', 'lamb', 'mutton'],
  ['سمك', 'fish'],
  ['تونه', 'tuna'],
  ['جمبري', 'روبيان', 'shrimp', 'prawn'],
  ['سلمون', 'salmon'],
  ['بيض', 'بيضه', 'egg', 'eggs'],
  ['لبن', 'حليب', 'milk'],
  ['زبادي', 'يوغورت', 'yogurt', 'yoghurt'],
  ['جبنه', 'جبن', 'cheese'],
  ['زبده', 'butter'],
  ['زيت', 'oil'],
  ['ارز', 'رز', 'rice'],
  ['عيش', 'خبز', 'bread'],
  ['مكرونه', 'باستا', 'pasta', 'macaroni'],
  ['بطاطس', 'بطاطا', 'potato', 'potatoes'],
  ['طماطم', 'بندوره', 'tomato'],
  ['خيار', 'cucumber'],
  ['جزر', 'carrot'],
  ['بصل', 'onion'],
  ['ثوم', 'garlic'],
  ['فلفل', 'pepper'],
  ['تفاح', 'apple'],
  ['موز', 'banana'],
  ['برتقال', 'orange'],
  ['فراوله', 'strawberry'],
  ['عنب', 'grape', 'grapes'],
  ['مانجو', 'mango'],
  ['اناناس', 'pineapple'],
  ['تمر', 'date', 'dates'],
  ['جوافه', 'guava'],
  ['خوخ', 'peach'],
  ['لوز', 'almond', 'almonds'],
  ['جوز', 'walnut', 'walnuts'],
  ['سوداني', 'peanut', 'peanuts'],
  ['فول', 'beans', 'fava'],
  ['عدس', 'lentil', 'lentils'],
  ['شوفان', 'oat', 'oats'],
  ['عسل', 'honey'],
  ['سكر', 'sugar'],
  ['شاي', 'tea'],
  ['قهوه', 'coffee'],
  ['عصير', 'juice'],
  ['شوكولاته', 'chocolate'],
  ['بيتزا', 'pizza'],
  ['برجر', 'هامبرجر', 'burger', 'hamburger'],
  ['ساندوتش', 'سندوتش', 'sandwich'],
  ['كبده', 'liver'],
  ['صدر', 'breast'],
  ['مشوي', 'grilled'],
  ['مسلوق', 'boiled'],
  ['مقلي', 'fried'],
  ['ني', 'نيي', 'raw'],
  ['مطبوخ', 'cooked'],
  ['بروتين', 'protein', 'واي', 'whey'],
  ['سبانخ', 'spinach'],
  ['كوسه', 'zucchini'],
  ['باذنجان', 'eggplant'],
  ['قرنبيط', 'cauliflower'],
  ['كرنب', 'cabbage'],
  ['ذره', 'corn'],
  ['بامي', 'okra'],
  ['كولا', 'cola', 'coke'],
  ['شيبسي', 'شيبس', 'chips'],
  ['مكسرات', 'nuts'],
  ['كرياتين', 'creatine'],
  ['خس', 'lettuce'],
  ['افوكادو', 'avocado'],
  ['زبيب', 'raisin', 'raisins'],
  ['لبنه', 'labneh'],
  ['قشطه', 'cream'],
];

final Map<String, Set<String>> _synMap = () {
  final m = <String, Set<String>>{};
  for (final g in _syn) {
    final n = g.map((w) => normAr(w)).where((w) => w.isNotEmpty).toSet();
    for (final w in n) {
      (m[w] ??= <String>{}).addAll(n);
    }
  }
  return m;
}();

int _lev(String a, String b, int cap) {
  if ((a.length - b.length).abs() > cap) return cap + 1;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var v = prev[j - 1] + cost;
      if (prev[j] + 1 < v) v = prev[j] + 1;
      if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
      cur[j] = v;
      if (v < rowMin) rowMin = v;
    }
    if (rowMin > cap) return cap + 1;
    prev = cur;
  }
  return prev[b.length];
}

final List<List<String>> _idx = [
  for (final f in FOODS) normAr('${f['n']}').split(' ').where((w) => w.isNotEmpty).map(_stripAl).toList()
];

double _tokScore(String q, List<String> nameToks) {
  final exp = <String>{q, ...(_synMap[q] ?? const <String>{})};
  var best = 0.0;
  for (final e in exp) {
    final isSyn = e != q;
    for (final n in nameToks) {
      double s = 0;
      if (n == e) {
        s = 3;
      } else if (n.startsWith(e)) {
        s = 2.2;
      } else if (e.length >= 3 && n.contains(e)) {
        s = 1.5;
      } else if (!isSyn && e.length >= 4) {
        final cap = e.length >= 7 ? 2 : 1;
        final d = _lev(n.length > e.length ? n.substring(0, e.length) : n, e, cap);
        if (d <= cap) s = d == 0 ? 2.0 : (d == 1 ? 1.0 : 0.8);
      }
      if (isSyn) s *= 0.95;
      if (s > best) best = s;
    }
  }
  return best;
}

/// بحث محلي في قاعدة الأطعمة: يدعم العربية والإنجليزية (عبر المرادفات)،
/// التشكيل والهمزات، والبحث الجزئي، وتصحيح الأخطاء الإملائية البسيطة.
List<Map<String, dynamic>> searchFoods(String query, {String cat = 'الكل', int limit = 80}) {
  final q = normAr(query);
  final qt = q.split(' ').where((w) => w.isNotEmpty).map(_stripAl).toList();
  final out = <MapEntry<double, int>>[];
  for (var i = 0; i < FOODS.length; i++) {
    if (cat != 'الكل' && FOODS[i]['cat'] != cat) continue;
    if (qt.isEmpty) {
      out.add(MapEntry(0, i));
      continue;
    }
    var total = 0.0;
    var ok = true;
    for (final t in qt) {
      final s = _tokScore(t, _idx[i]);
      if (s == 0) {
        ok = false;
        break;
      }
      total += s;
    }
    if (!ok) continue;
    if (_idx[i].isNotEmpty && _idx[i].first.startsWith(qt.first)) total += 1;
    total -= _idx[i].length * 0.05; // الأسماء الأقصر أولًا
    out.add(MapEntry(total, i));
  }
  if (qt.isNotEmpty) out.sort((a, b) => b.key.compareTo(a.key));
  return [for (final e in out.take(limit)) FOODS[e.value]];
}

/// تسجيل طعام جديد (مضاف بواسطة المستخدم) في قاعدة البحث أثناء التشغيل.
/// يستبدل نفس الاسم إذا كان مضافًا من قبل بواسطة المستخدم، ولا يلمس الأطعمة المدمجة.
void registerFood(Map<String, dynamic> f) {
  final nm = normAr('${f['n']}');
  final i = FOODS.indexWhere((x) => x['custom'] == true && normAr('${x['n']}') == nm);
  final toks = nm.split(' ').where((w) => w.isNotEmpty).map(_stripAl).toList();
  if (i >= 0) {
    FOODS[i] = f;
    _idx[i] = toks;
  } else {
    FOODS.add(f);
    _idx.add(toks);
  }
  final cat = '${f['cat']}';
  if (cat.isNotEmpty && !foodCats.contains(cat)) foodCats.add(cat);
}

/// يحذف طعامًا مضافًا من المستخدم من قاعدة البحث الحية.
void unregisterFood(String name) {
  final nm = normAr(name);
  final i = FOODS.indexWhere((x) => x['custom'] == true && normAr('${x['n']}') == nm);
  if (i >= 0) {
    FOODS.removeAt(i);
    _idx.removeAt(i);
  }
}

/// تحميل الأطعمة المضافة من بيانات المستخدم المحفوظة (يُستدعى بعد تحميل المخزن).
void registerCustomFoods() {
  final l = store.db['customFoods'];
  if (l is! List) return;
  for (final x in l) {
    if (x is Map && '${x['n']}'.isNotEmpty) registerFood(Map<String, dynamic>.from(x)..['custom'] = true);
  }
}
