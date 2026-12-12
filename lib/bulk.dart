import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'foodsearch.dart';
import 'store.dart';
import 'ui.dart';

/// إضافة أطعمة بالجملة: الصق نصًا فيه أطعمة كثيرة (سطر لكل طعام) والتطبيق يفهم الاسم والقيم والتصنيف.
/// القيم دائمًا تُحفظ "لكل 100 جرام" (لو كتبت قيم لحصة مختلفة تُحوَّل تلقائيًا).

class ParsedFood {
  String name;
  double? k, p, c, f, fi, su;
  String cat;
  double basis; // الجرامات التي تخصها القيم المكتوبة
  String src = 'أضفته أنا';
  final List<String> notes = [];
  String? error;
  ParsedFood(this.name, this.cat, this.basis);

  bool get ok => error == null;

  // القيم لكل 100 جم
  double? per100(double? v) => v == null ? null : v * 100 / basis;

  Map<String, dynamic> toFood() => {
        'n': name,
        'cat': cat,
        'src': src,
        'custom': true,
        'k': per100(k) ?? 0.0,
        'p': per100(p) ?? 0.0,
        'c': per100(c) ?? 0.0,
        'f': per100(f) ?? 0.0,
        if (fi != null) 'fi': per100(fi),
        if (su != null) 'su': per100(su),
        'g0': basis.round(),
        'added': today(),
      };
}

// ───────────── كلمات مفتاحية (بعد normAr) ─────────────
const Map<String, List<String>> _kw = {
  'k': ['سعره', 'سعرات', 'سعر', 'كالوري', 'كالوريز', 'كاليري', 'حراري', 'حراريه', 'kcal', 'cal', 'cals', 'calories', 'calorie', 'كيلو'],
  'p': ['بروتين', 'بروتينات', 'protein', 'proteins', 'prot'],
  'c': ['كارب', 'كاربس', 'كربوهيدرات', 'كربوهيدرات', 'كربو', 'نشويات', 'carb', 'carbs', 'carbohydrate', 'carbohydrates'],
  'f': ['دهون', 'دهن', 'دسم', 'fat', 'fats'],
  'fi': ['الياف', 'ليف', 'fiber', 'fibre'],
  'su': ['سكر', 'سكريات', 'sugar', 'sugars'],
};

final Map<String, String> _kwMap = () {
  final m = <String, String>{};
  _kw.forEach((k, l) {
    for (final w in l) {
      m[normAr(w)] = k;
    }
  });
  return m;
}();

// كلمات وحدات تُتجاهل بعد الرقم
const Set<String> _units = {'g', 'gm', 'gram', 'grams', 'جم', 'جرام', 'غرام', 'جرامات', 'kcal', 'cal', 'ml', 'مل', 'mg', 'كيلو', 'سعره', 'سعرات'};

// تصنيف تلقائي بالكلمات (يُستخدم لو مفيش طعام شبيه في القاعدة)
const List<List<dynamic>> _catRules = [
  ['مكملات', ['واي', 'whey', 'كرياتين', 'creatine', 'بروتين بار', 'bcaa', 'اوميجا', 'omega', 'مكمل', 'جينر', 'gainer', 'كازين', 'casein', 'ايزوليت', 'isolate', 'بري ورك', 'pre workout']],
  ['مشروبات', ['عصير', 'مشروب', 'شاي', 'قهوه', 'كولا', 'بيبسي', 'سفن', 'ميرندا', 'juice', 'drink', 'cola', 'coffee', 'tea', 'سموذي', 'ريد بول', 'مياه غازيه']],
  ['ألبان وبيض', ['لبن', 'حليب', 'زبادي', 'جبنه', 'جبن', 'قريش', 'رايب', 'بيض', 'milk', 'yogurt', 'cheese', 'egg', 'لبنه', 'قشطه']],
  ['لحوم وفراخ', ['فراخ', 'دجاج', 'لحمه', 'لحم', 'كبده', 'كفته', 'ديك رومي', 'بانيه', 'chicken', 'beef', 'meat', 'turkey', 'مفروم', 'استيك', 'برجر لحم', 'سجق', 'بسطرمه']],
  ['أسماك', ['سمك', 'تونه', 'جمبري', 'سلمون', 'سردين', 'بلطي', 'fish', 'tuna', 'salmon', 'shrimp', 'ماكريل']],
  ['فواكه', ['تفاح', 'موز', 'برتقال', 'فراوله', 'عنب', 'مانجو', 'بطيخ', 'تمر', 'جوافه', 'خوخ', 'رمان', 'كمثري', 'اناناس', 'apple', 'banana', 'orange', 'مشمش', 'كيوي', 'يوسفي', 'ليمون']],
  ['خضار', ['خس', 'خيار', 'طماطم', 'جزر', 'بصل', 'فلفل', 'كوسه', 'باذنجان', 'سبانخ', 'بروكلي', 'قرنبيط', 'كرنب', 'جرجير', 'ملوخيه', 'بامي', 'بسله', 'salad', 'سلطه']],
  ['مكسرات ودهون', ['لوز', 'جوز', 'فستق', 'كاجو', 'بندق', 'سوداني', 'زبده', 'زيت', 'سمن', 'طحينه', 'nuts', 'butter', 'oil', 'مكسرات', 'بذور', 'سمسم', 'لب']],
  ['وجبات سريعة', ['بيتزا', 'برجر', 'شاورما', 'كريسبي', 'بطاطس مقليه', 'ناجتس', 'ساندوتش', 'سندوتش', 'هوت دوج', 'pizza', 'burger', 'fries', 'ماكدونالدز', 'كنتاكي', 'ويمبي', 'تاكو', 'كرانشي']],
  ['مصري', ['فول', 'طعميه', 'فلافل', 'كشري', 'ملوخيه', 'محشي', 'فته', 'مسقعه', 'حواوشي', 'كبسه', 'مهلبيه', 'بلدي', 'فطير', 'كحك', 'بسبوسه', 'كنافه', 'قطايف', 'رز بلبن', 'ام علي', 'مخلل', 'بصاره', 'عدس']],
  ['نشويات', ['ارز', 'رز', 'مكرونه', 'عيش', 'خبز', 'شوفان', 'بطاطس', 'بطاطا', 'كورن فليكس', 'بسكويت', 'توست', 'دقيق', 'نودلز', 'rice', 'pasta', 'bread', 'oat', 'كيك', 'جرانولا', 'كراكرز', 'سباجيتي', 'شيبسي', 'شيبس', 'بيتي فور', 'ويفر', 'شوكولاته', 'حلويات', 'مربى', 'عسل']],
  ['صلصات وتوابل', ['صلصه', 'كاتشب', 'مايونيز', 'مسترده', 'خل', 'صوص', 'توابل', 'sauce', 'ketchup', 'dressing']],
];

String guessCat(String name) {
  final n = normAr(name);
  if (n.isEmpty) return 'منتجات';
  // 1) أقرب طعام موجود في القاعدة (المدمجة أولًا)
  final r = searchFoods(name, limit: 3);
  final nt = n.split(' ').where((w) => w.length >= 2).toSet();
  for (final x in r) {
    final ft = normAr('${x['n']}').split(' ').where((w) => w.length >= 2).toSet();
    if (ft.isNotEmpty && nt.intersection(ft).isNotEmpty) return '${x['cat']}';
  }
  // 2) قواعد الكلمات
  final toks = ' $n ';
  for (final rule in _catRules) {
    for (final w in rule[1] as List<String>) {
      final nw = normAr(w);
      if (nw.isNotEmpty && toks.contains(' $nw')) return rule[0] as String;
    }
  }
  return 'منتجات';
}

class _Tok {
  final String t; // 'n' رقم، 'm' رمز، 'w' كلمة
  final String s;
  final double v;
  _Tok(this.t, this.s, [this.v = 0]);
}

List<_Tok> _tokenize(String line) {
  final out = <_Tok>[];
  final re = RegExp(r'(\d+(?:\.\d+)?)|([*+/^@#])|(?<![\w\u0600-\u06FF])-(?=\d)|([^\s\d*+/^@#,،;؛:|=()\[\]{}]+)');
  for (final m in re.allMatches(line)) {
    if (m.group(1) != null) {
      out.add(_Tok('n', m.group(1)!, double.parse(m.group(1)!)));
    } else if (m.group(2) != null) {
      out.add(_Tok('m', m.group(2)!));
    } else if (m.group(3) != null) {
      out.add(_Tok('w', m.group(3)!));
    } else {
      out.add(_Tok('m', '-'));
    }
  }
  return out;
}

String _prep(String s) {
  var t = s;
  const ind = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ind[i], '$i');
  }
  t = t.replaceAll('٫', '.').replaceAll('٬', '').replaceAll('\u200f', '').replaceAll('\u200e', '');
  return t;
}

/// تحليل سطر واحد. يرجع null لو السطر فاضي.
ParsedFood? parseLine(String raw, {String defaultCat = 'تلقائي'}) {
  var line = _prep(raw).trim();
  if (line.isEmpty) return null;
  // شيل ترقيم القوائم في أول السطر: "1- " أو "• "
  line = line.replaceFirst(RegExp(r'^\s*(?:[•\-–—]\s+|\d+\s*[\-.)]\s+)'), '');

  // الأساس (لكل كام جرام)
  var basis = 100.0;
  final bm = RegExp(r'(?:لكل|per|every)\s*(\d+(?:\.\d+)?)\s*(?:g|gm|gram|grams|جم|جرام|غرام|ml|مل)', caseSensitive: false).firstMatch(line) ??
      RegExp(r'@\s*(\d+(?:\.\d+)?)').firstMatch(line);
  if (bm != null) {
    final v = double.tryParse(bm.group(1)!);
    if (v != null && v > 0) basis = v;
    line = line.replaceRange(bm.start, bm.end, ' ');
  }

  // تصنيف صريح: #كلمة (حتى الرمز التالي أو أول رقم)
  String? catTag;
  final cm = RegExp(r'#\s*([^\d*+/^@#]+)').firstMatch(line);
  if (cm != null) {
    catTag = cm.group(1)!.trim().replaceAll(RegExp(r'[,،;؛:|]+$'), '').trim();
    line = line.replaceRange(cm.start, cm.end, ' ');
  }

  // فاصل اسم صريح: أول ":" أو "|" أو " . " أو "=" أو "،" قبل أي رقم
  String? explicitName;
  final nm = RegExp(r'^([^\d*+/^@#]*?)\s*(?::|\||(?<=\D)\.(?=\s|$)|=|،)\s*(.*)$').firstMatch(line);
  if (nm != null && nm.group(1)!.trim().isNotEmpty) {
    explicitName = nm.group(1)!.trim();
    line = nm.group(2)!;
  }

  final toks = _tokenize(line);
  // أين يبدأ الجزء الرقمي؟
  int firstNum = toks.indexWhere((t) => t.t == 'n' || t.t == 'm');
  final hasSym = toks.any((t) => t.t == 'm');

  // مرشحات الكلمات المفتاحية
  final kwIdx = <int, String>{};
  for (var i = 0; i < toks.length; i++) {
    if (toks[i].t != 'w') continue;
    final key = _kwMap[normAr(toks[i].s)];
    if (key == null) continue;
    final nextNum = i + 1 < toks.length && toks[i + 1].t == 'n';
    final prevNum = i > 0 && toks[i - 1].t == 'n';
    if (nextNum || prevNum) kwIdx[i] = key;
  }
  final kwMode = !hasSym && kwIdx.values.toSet().length >= 2;

  // ───── الاسم ─────
  int nameEnd;
  if (explicitName != null) {
    nameEnd = 0;
  } else if (kwMode) {
    final first = kwIdx.keys.reduce((a, b) => a < b ? a : b);
    // لو الرقم قبل الكلمة المفتاحية مباشرة، الرقم هو بداية الجزء الرقمي
    nameEnd = (first > 0 && toks[first - 1].t == 'n') ? first - 1 : first;
    if (firstNum >= 0 && firstNum < nameEnd) nameEnd = firstNum;
  } else {
    nameEnd = firstNum < 0 ? toks.length : firstNum;
  }
  final nameWords = explicitName != null ? <String>[explicitName] : [for (var i = 0; i < nameEnd; i++) if (toks[i].t == 'w') toks[i].s];
  var name = nameWords.join(' ').trim().replaceAll(RegExp(r'[\-–—:|]+$'), '').trim();
  final cat = catTag != null && catTag.isNotEmpty ? catTag : (defaultCat == 'تلقائي' ? guessCat(name) : defaultCat);
  final pf = ParsedFood(name, cat, basis);
  if (name.isEmpty) {
    pf.error = 'مفيش اسم قبل الأرقام';
    return pf;
  }
  if (name.length > 60) {
    pf.error = 'الاسم طويل جدًا (أكتر من 60 حرف). افصله بـ : أو |';
    return pf;
  }

  // ───── القيم ─────
  final vals = <String, double>{};
  final rest = explicitName != null ? toks : toks.sublist(nameEnd.clamp(0, toks.length).toInt());
  if (hasSym) {
    for (var i = 0; i < rest.length - 1; i++) {
      if (rest[i].t == 'm' && rest[i + 1].t == 'n') {
        final key = const {'*': 'k', '+': 'p', '/': 'c', '-': 'f', '^': 'fi'}[rest[i].s];
        if (key != null) vals[key] = rest[i + 1].v;
      }
    }
  } else if (kwMode) {
    final numFirst = rest.isNotEmpty && rest.first.t == 'n';
    final used = <int>{};
    for (var i = 0; i < rest.length; i++) {
      if (rest[i].t != 'w') continue;
      final key = _kwMap[normAr(rest[i].s)];
      if (key == null) continue;
      int? j;
      if (numFirst) {
        if (i > 0 && rest[i - 1].t == 'n' && !used.contains(i - 1)) j = i - 1;
      } else {
        if (i + 1 < rest.length && rest[i + 1].t == 'n' && !used.contains(i + 1)) {
          j = i + 1;
        } else if (i > 0 && rest[i - 1].t == 'n' && !used.contains(i - 1)) {
          j = i - 1;
        }
      }
      if (j != null && !vals.containsKey(key)) {
        vals[key] = rest[j].v;
        used.add(j);
      }
    }
  } else {
    // رقم + وحدة جرام كأول رقم (مثل: تونة 100 جم 130 29 0 1) = أساس القيم مش سعرات
    final nums = <double>[];
    for (var i = 0; i < rest.length; i++) {
      if (rest[i].t != 'n') continue;
      final nx = (i + 1 < rest.length && rest[i + 1].t == 'w') ? normAr(rest[i + 1].s) : '';
      if (nums.isEmpty && basis == 100 && bm == null && const {'g', 'gm', 'gram', 'grams', 'جم', 'جرام', 'غرام', 'ml', 'مل'}.contains(nx) && rest[i].v > 0) {
        pf.basis = rest[i].v;
        continue;
      }
      nums.add(rest[i].v);
    }
    const order = ['k', 'p', 'c', 'f', 'fi'];
    for (var i = 0; i < nums.length && i < order.length; i++) {
      vals[order[i]] = nums[i];
    }
    if (nums.length > 5) pf.notes.add('فيه أرقام زيادة اتجاهلت (أخدت أول 5 فقط)');
    if (nums.isNotEmpty && nums.length < 4) pf.notes.add('الأرقام أقل من 4: الناقص اتحسب صفر');
  }
  pf.k = vals['k'];
  pf.p = vals['p'];
  pf.c = vals['c'];
  pf.f = vals['f'];
  pf.fi = vals['fi'];
  pf.su = vals['su'];

  finalizeParsed(pf);
  return pf;
}

/// فحص منطقي موحّد (يستخدم من اللصق بالجملة ومن قراءة الملصق).
void finalizeParsed(ParsedFood pf) {
  if (pf.k == null && (pf.p != null || pf.c != null || pf.f != null)) {
    pf.k = (pf.p ?? 0) * 4 + (pf.c ?? 0) * 4 + (pf.f ?? 0) * 9;
    pf.notes.add('السعرات اتحسبت من الماكروز (4/4/9)');
  }
  if (pf.k == null) {
    pf.error = 'مش لاقي سعرات ولا ماكروز';
    return;
  }
  if (pf.p == null && pf.c == null && pf.f == null) {
    pf.notes.add('البروتين والكارب والدهون = 0 (مش مكتوبين)');
  }
  // فحص منطقي (لكل 100 جم)
  final k100 = pf.per100(pf.k) ?? 0;
  if (k100 < 0 || k100 > 910) {
    pf.error = 'السعرات ${k100.round()} لكل 100 جم غير منطقية (الحد الأقصى ~900)';
    return;
  }
  final mac = (pf.per100(pf.p) ?? 0) + (pf.per100(pf.c) ?? 0) + (pf.per100(pf.f) ?? 0);
  if (mac > 105) {
    pf.error = 'مجموع البروتين والكارب والدهون ${mac.round()} جم لكل 100 جم (أكتر من 100). راجع الأرقام أو الأساس (لكل كام جرام)';
    return;
  }
  final calc = (pf.p ?? 0) * 4 + (pf.c ?? 0) * 4 + (pf.f ?? 0) * 9;
  if (calc > 0 && pf.k! > 0 && (pf.k! - calc).abs() > 40 && (pf.k! - calc).abs() / pf.k! > .3) {
    pf.notes.add('السعرات (${pf.k!.round()}) مختلفة عن اللي الماكروز بتطلّعه (~${calc.round()}). اتأكد من الأرقام');
  }
  if (pf.basis != 100) pf.notes.add('اتحوّلت من ${pf.basis.round()} جم إلى لكل 100 جم');
}

List<ParsedFood> parseBulk(String text, {String defaultCat = 'تلقائي'}) {
  final out = <ParsedFood>[];
  // أسطر، أو فاصلة منقوطة بين أكثر من طعام في نفس السطر
  for (final l in text.split(RegExp(r'[\n\r]+|[;؛]'))) {
    final p = parseLine(l, defaultCat: defaultCat);
    if (p != null) out.add(p);
  }
  return out;
}

/// يحفظ الأطعمة الصالحة. يرجع (عدد المضاف، عدد المحدّث).
(int, int) saveParsed(List<ParsedFood> l) {
  final db = store.db['customFoods'] as List;
  var added = 0, updated = 0;
  for (final p in l.where((x) => x.ok)) {
    final f = p.toFood();
    final nm = normAr(p.name);
    // لو الاسم مطابق لطعام مدمج، نميّز الجديد حتى لا نلتبس
    final clash = FOODS.any((x) => x['custom'] != true && normAr('${x['n']}') == nm);
    if (clash) f['n'] = '${p.name} (أنا)';
    final i = db.indexWhere((x) => normAr('${x['n']}') == normAr('${f['n']}'));
    if (i >= 0) {
      db[i] = f;
      updated++;
    } else {
      db.add(f);
      added++;
    }
    registerFood(Map<String, dynamic>.from(f));
  }
  store.touch();
  return (added, updated);
}

const _sample = '''عيش بلدي 270 9 55 1.5 5
بيض مسلوق: سعرات 155 بروتين 13 كارب 1.1 دهون 11
واي بروتين *120 +24 /3 -1.5 @30 #مكملات
Greek yogurt - calories 59, protein 10g, carbs 3.6g, fat 0.4g
تونة 130 سعرات 29 بروتين 0 كارب 1 دهون''';

class BulkAddPage extends StatefulWidget {
  const BulkAddPage({super.key});
  @override
  State<BulkAddPage> createState() => _BulkS();
}

class _BulkS extends State<BulkAddPage> {
  final ctl = TextEditingController();
  String cat = 'تلقائي';
  List<ParsedFood> rows = [];
  bool saved = false;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  void reparse() {
    setState(() {
      rows = parseBulk(ctl.text, defaultCat: cat);
      saved = false;
    });
  }

  Future<void> paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    final t = d?.text ?? '';
    if (t.trim().isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الحافظة فاضية')));
      return;
    }
    ctl.text = ctl.text.trim().isEmpty ? t : '${ctl.text.trimRight()}\n$t';
    reparse();
  }

  void save() {
    final good = rows.where((x) => x.ok).toList();
    if (good.isEmpty) return;
    final r = saveParsed(good);
    HapticFeedback.mediumImpact();
    setState(() {
      saved = true;
      rows = rows.where((x) => !x.ok).toList();
      if (rows.isEmpty) ctl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف ${r.$1} طعام${r.$2 > 0 ? ' واتحدّث ${r.$2}' : ''}. هتلاقيهم في البحث فورًا.')));
  }

  Widget legend(BuildContext c) {
    Widget row(String sym, String what) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Container(
              width: 34,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 3),
              decoration: BoxDecoration(color: kAc.withOpacity(.15), borderRadius: BorderRadius.circular(8)),
              child: Text(sym, style: TextStyle(fontWeight: FontWeight.w800, color: c.ac))),
          const SizedBox(width: 10),
          Expanded(child: Text(what, style: TextStyle(color: c.tx, fontSize: 13)))
        ]));
    return card(
        c,
        Theme(
            data: Theme.of(c).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text('الرموز وإزاي أكتب؟', style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('كل طعام في سطر. أي كلمة قبل أول رقم أو رمز = اسم الطعام تلقائيًا. القيم لكل 100 جم، إلا لو كتبت غير كده.', style: TextStyle(color: c.mu, fontSize: 12.5, height: 1.6)),
                  gap(8),
                  Text('طريقة 1: أرقام بالترتيب', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                  Text('الاسم ثم: سعرات، بروتين، كارب، دهون، (ألياف اختياري)\nعيش بلدي 270 9 55 1.5 5', style: TextStyle(color: c.mu, fontSize: 13, height: 1.6)),
                  gap(8),
                  Text('طريقة 2: رموز (الترتيب حر)', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                  row('*', 'سعرات'),
                  row('+', 'بروتين'),
                  row('/', 'كارب'),
                  row('-', 'دهون (اكتبها لازم لازقة في الرقم: -1.5)'),
                  row('^', 'ألياف'),
                  row('@', 'القيم دي لكام جرام (مثلًا @30 = لكل 30 جم)'),
                  row('#', 'التصنيف (مثلًا #مكملات #ألبان وبيض). لو مكتبتهوش بيتصنف تلقائيًا'),
                  row(':', 'نهاية الاسم لو الاسم فيه أرقام أو طويل (أو | أو . أو =)'),
                  Text('واي بروتين *120 +24 /3 -1.5 @30 #مكملات', style: TextStyle(color: c.mu, fontSize: 13, height: 1.6)),
                  gap(8),
                  Text('طريقة 3: كلمات (زي ما بتلصق من جوجل)', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                  Text('بيض مسلوق: سعرات 155 بروتين 13 كارب 1.1 دهون 11\nGreek yogurt calories 59 protein 10g carbs 3.6g fat 0.4g\nمفهوم: سعرات/كالوري/kcal • بروتين/protein • كارب/كربوهيدرات/carbs • دهون/fat • ألياف/fiber • سكر/sugar', style: TextStyle(color: c.mu, fontSize: 13, height: 1.6)),
                  gap(8),
                  Text('لو كتبت «لكل 50 جم» أو @50 القيم بتتحوّل لـ100 جم تلقائيًا. لو السعرات ناقصة بتتحسب من الماكروز.', style: TextStyle(color: c.mu, fontSize: 12.5, height: 1.6)),
                  gap(6),
                ])));
  }

  @override
  Widget build(BuildContext c) {
    final good = rows.where((x) => x.ok).length, bad = rows.length - good;
    final cats = ['تلقائي', ...foodCats.where((x) => x != 'الكل' && x != 'Open Food Facts')];
    return Scaffold(
        appBar: AppBar(title: const Text('إضافة أطعمة بالجملة')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          legend(c),
          Row(children: [
            Expanded(child: btn(c, 'الصق من الحافظة', paste, i: Icons.content_paste)),
            const SizedBox(width: 8),
            Expanded(
                child: btn(c, 'جرّب مثال', () {
              ctl.text = _sample;
              reparse();
            }, ghost: true, i: Icons.auto_awesome))
          ]),
          gap(10),
          TextField(
              controller: ctl,
              minLines: 6,
              maxLines: 14,
              onChanged: (_) => reparse(),
              style: TextStyle(color: c.tx, height: 1.5),
              decoration: InputDecoration(
                  hintText: 'الصق هنا… كل طعام في سطر\nعيش بلدي 270 9 55 1.5',
                  hintStyle: TextStyle(color: c.mu, fontSize: 14),
                  filled: true,
                  fillColor: c.c2,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
          gap(10),
          Row(children: [
            Text('التصنيف الافتراضي:', style: TextStyle(color: c.mu, fontSize: 13)),
            const SizedBox(width: 8),
            Expanded(child: drop(c, cats.contains(cat) ? cat : 'تلقائي', {for (final x in cats) x: x}, (v) {
              cat = v;
              reparse();
            }))
          ]),
          if (rows.isNotEmpty) ...[
            h2(c, 'المعاينة: $good صالح${bad > 0 ? ' • $bad فيهم مشكلة' : ''}'),
            for (var i = 0; i < rows.length; i++) _rowCard(c, rows[i], i),
            gap(6),
            btn(c, good == 0 ? 'مفيش حاجة صالحة للحفظ' : 'احفظ $good طعام', good == 0 ? () {} : save, i: Icons.check)
          ] else if (saved)
            emptyState(c, Icons.check_circle_outline, 'اتحفظوا', 'ابحث عنهم من صفحة التغذية، أو الصق دفعة جديدة.'),
          _mine(c),
          gap(30)
        ]));
  }

  Widget _rowCard(BuildContext c, ParsedFood p, int i) {
    String v(double? x) => x == null ? '—' : (x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1));
    final col = p.ok ? c.ln : kBad.withOpacity(.6);
    return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(14), border: Border.all(color: col)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(p.ok ? Icons.check_circle : Icons.error_outline, color: p.ok ? kGood : kBad, size: 22),
          const SizedBox(width: 10),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name.isEmpty ? '(بدون اسم)' : p.name, style: TextStyle(fontWeight: FontWeight.w800, color: c.tx)),
            if (p.ok) ...[
              Text('${v(p.k)} kcal • ب ${v(p.p)} • ك ${v(p.c)} • د ${v(p.f)}${p.fi != null ? ' • ألياف ${v(p.fi)}' : ''}  ${p.basis == 100 ? '(لكل 100 جم)' : '(لكل ${p.basis.round()} جم)'}',
                  style: TextStyle(color: c.mu, fontSize: 12.5)),
              Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: kAc.withOpacity(.12), borderRadius: BorderRadius.circular(10)),
                  child: Text(p.cat, style: TextStyle(fontSize: 11.5, color: c.ac)))
            ] else
              Text(p.error!, style: const TextStyle(color: kBad, fontSize: 12.5)),
            for (final n in p.notes) Text('• $n', style: const TextStyle(color: kWarn, fontSize: 12))
          ])),
          IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => rows.removeAt(i)),
              icon: Icon(Icons.close, color: c.mu, size: 20))
        ]));
  }

  Widget _mine(BuildContext c) {
    final l = store.db['customFoods'] as List;
    if (l.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      h2(c, 'أطعمتي المضافة (${l.length})'),
      for (final x in l.reversed.take(40).toList())
        Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: c.c1, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.ln)),
            child: Row(children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['n']}', style: TextStyle(fontWeight: FontWeight.w700, color: c.tx)),
                Text('${x['cat']} • ${num0(x['k']).round()} kcal • ب ${num0(x['p']).round()} (لكل 100 جم)', style: TextStyle(color: c.mu, fontSize: 12))
              ])),
              IconButton(
                  onPressed: () {
                    final item = Map<String, dynamic>.from(x as Map);
                    l.remove(x);
                    unregisterFood('${item['n']}');
                    store.touch();
                    setState(() {});
                    ScaffoldMessenger.of(c).showSnackBar(SnackBar(
                        content: Text('اتحذف «${item['n']}»'),
                        action: SnackBarAction(
                            label: 'تراجع',
                            onPressed: () {
                              l.add(item);
                              registerFood(Map<String, dynamic>.from(item)..['custom'] = true);
                              store.touch();
                              if (mounted) setState(() {});
                            })));
                  },
                  icon: Icon(Icons.delete_outline, color: c.mu))
            ]))
    ]);
  }
}
