import 'dart:convert';
import '../foodsearch.dart' show normAr;

/// أوامر JSON. أي مصدر (قواعد أو نموذج) لازم يعدّي على validateCommand،
/// والتنفيذ بيحصل في كود التطبيق فقط.
const writeActions = {'log_water', 'add_food', 'log_workout'};

const _schema = <String, Set<String>>{
  'log_water': {'ml'},
  'add_food': {'food', 'grams'},
  'get_remaining_protein': {},
  'get_remaining_calories': {},
  'explain_exercise': {'exercise'},
  'log_workout': {'exercise', 'weight_kg', 'reps', 'sets'},
  'get_weight_progress': {},
  'get_daily_summary': {},
};

bool _num(dynamic v, num min, num max) => v is num && v.isFinite && v >= min && v <= max;
bool _str(dynamic v) => v is String && v.trim().isNotEmpty && v.length <= 80;

/// null = الأمر مرفوض (اسم مجهول، حقل ناقص أو زائد، أو قيمة خارج الحدود).
Map<String, dynamic>? validateCommand(Map<String, dynamic> c) {
  final keys = _schema[c['action']];
  if (keys == null) return null;
  final got = c.keys.where((k) => k != 'action').toSet();
  if (got.length != keys.length || !got.containsAll(keys)) return null;
  final ok = switch (c['action']) {
    'log_water' => c['ml'] is int && _num(c['ml'], 1, 5000),
    'add_food' => _str(c['food']) && _num(c['grams'], 1, 3000),
    'explain_exercise' => _str(c['exercise']),
    'log_workout' => _str(c['exercise']) && _num(c['weight_kg'], 0, 500) && c['reps'] is int && _num(c['reps'], 1, 100) && c['sets'] is int && _num(c['sets'], 1, 20),
    _ => true,
  };
  return ok ? c : null;
}

String _digits(String s) {
  var t = s;
  const ind = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ind[i], '$i');
  }
  return t.replaceAll('٫', '.');
}

const _n = r'(\d+(?:\.\d+)?)';

/// يحلل جملة مصرية/عربية لأمر. null = مش أمر.
Map<String, dynamic>? parseCommand(String raw) {
  final n = normAr(raw);
  final t = _digits(raw).replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll(RegExp('[\u064B-\u065F]'), '');
  final question = RegExp(r'[?؟]|(^| )(كام|كم|ازاي|هل|المفروض|ينفع|لو)( |$)').hasMatch('$raw $n');
  final negated = RegExp(r'(^| )(ما|مش|ماشربتش|مشربتش|ماكلتش|مكلتش|ملعبتش|هشرب|هاكل|امسح|احذف)( |$)').hasMatch(n);

  if (!question && !negated) {
    final water = RegExp(r'(^| )(ال)?(ميه|مياه|ماء|مايه|مايا)( |$)').hasMatch(n);
    if (water && RegExp(r'(^| )(شربت|سجل|ضيف|اضف|زود)( |$)').hasMatch(n)) {
      final ml = _waterMl(t);
      final c = ml == null ? null : validateCommand({'action': 'log_water', 'ml': ml});
      if (c != null) return c;
      return null;
    }
    final w = RegExp('$_n\\s*(?:كيلو|كجم|kg)').firstMatch(t);
    final r = RegExp('$_n\\s*(?:عده|عدات|تكرار|تكرارات|rep)').firstMatch(t);
    if (r != null && RegExp(r'(^| )(سجل|لعبت|عملت|ضيف|اضف)( |$)').hasMatch(n)) {
      final s = RegExp('$_n\\s*(?:مجموعه|مجموعات|مجاميع|جولات|set)').firstMatch(t);
      final name = n
          .replaceAll(RegExp(r'\d+( \d+)?'), ' ')
          .replaceAll(RegExp(r'(^| )(سجل|لعبت|عملت|ضيف|اضف|تمرين|كيلو|كجم|kg|عده|عدات|تكرار|تكرارات|مجموعه|مجموعات|مجاميع|جولات|في|ب|بوزن|وزن)(?= |$)'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      return validateCommand({
        'action': 'log_workout',
        'exercise': name,
        'weight_kg': w == null ? 0 : double.parse(w.group(1)!),
        'reps': double.parse(r.group(1)!).round(),
        'sets': s == null ? 1 : double.parse(s.group(1)!).round(),
      });
    }
    final g = RegExp('$_n\\s*(كيلو|كجم|kg|جرام|غرام|جم|gm|g)(?![a-zء-ي])').firstMatch(t);
    if (g != null && RegExp(r'(^| )(اكلت|كلت|سجل|ضيف|اضف)( |$)').hasMatch(n)) {
      final grams = double.parse(g.group(1)!) * (const {'كيلو', 'كجم', 'kg'}.contains(g.group(2)) ? 1000 : 1);
      final food = n
          .replaceAll(RegExp(r'\d+( \d+)?'), ' ')
          .replaceAll(RegExp(r'(^| )(اكلت|كلت|سجل|ضيف|اضف|كيلو|كجم|kg|جرام|غرام|جم|gm|g|من)(?= |$)'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      return validateCommand({'action': 'add_food', 'food': food, 'grams': grams});
    }
  }
  if (RegExp(r'(تطور|تقدم|تغير) وزني|وزني (عامل|اتغير|نزل|زاد)').hasMatch(n)) return {'action': 'get_weight_progress'};
  if (RegExp(r'ملخص (اليوم|النهارده|يومي)').hasMatch(n)) return {'action': 'get_daily_summary'};
  return null;
}

int? _waterMl(String t) {
  final m = RegExp('$_n\\s*(لتر|مللي|ملي|مل|ml|l|كوبايه|كوبايات|كوب|اكواب)(?![a-zء-ي])').firstMatch(t);
  double? ml;
  // «لتر» أو «كوباية» من غير رقم = واحدة فقط لو مفيش قبلها عدد مكتوب بالحروف (تلاتة لتر).
  bool alone(String unit) => RegExp('(^|\\s)(شربت|سجل|ضيف|اضف|زود|ميه|مياه|ماء|مايه)\\s+$unit').hasMatch(t);
  if (m != null) {
    final u = m.group(2)!;
    final mult = (u == 'لتر' || u == 'l') ? 1000 : (u.startsWith('ك') || u == 'اكواب') ? 250 : 1;
    ml = double.parse(m.group(1)!) * mult;
  } else if (t.contains('لترين')) {
    ml = 2000;
  } else if (t.contains('نص لتر')) {
    return 500;
  } else if (t.contains('ربع لتر')) {
    return 250;
  } else if (alone('لتر')) {
    ml = 1000;
  } else if (t.contains('كوبايتين')) {
    ml = 500;
  } else if (alone('كوبايه')) {
    ml = 250;
  }
  if (ml == null) return null;
  if (RegExp(r'(لتر|لترين)\s*و\s*(نص|نصف)').hasMatch(t)) ml += 500;
  if (RegExp(r'لتر\s*و\s*ربع').hasMatch(t)) ml += 250;
  return ml.round();
}

/// جملة تبدو تسجيلًا ولم تفهمها القواعد؟ عندها فقط نسأل النموذج.
bool looksLikeLog(String raw) {
  final n = normAr(raw);
  if (RegExp(r'[?؟]').hasMatch(raw) || RegExp(r'(^| )(كام|كم|ازاي|هل|المفروض|ينفع|لو|ما|مش|امسح|احذف|هشرب|هاكل)( |$)').hasMatch(n)) return false;
  return RegExp(r'(^| )و?(شربت|اكلت|كلت|اتغديت|اتعشيت|فطرت|ضربت|خدت|لعبت|عملت|شلت|اتمرنت|سجل|سجلي|ضيف|ضيفلي|اضف)( |$)').hasMatch(n);
}

String modelCommandPrompt(String user) => '''
حوّل كلام المستخدم لأمر JSON واحد فقط بدون أي كلام تاني. الأشكال المسموحة:
{"action":"log_water","ml":500}
{"action":"add_food","food":"اسم الأكل","grams":200}
{"action":"log_workout","exercise":"اسم التمرين","weight_kg":60,"reps":10,"sets":3}
{"action":"none"}
لو الكمية بالجرام أو عدد التكرارات مش مذكورين، رد بـ {"action":"none"}. متخمنش أرقام.
الكلام: $user''';

/// يقرأ رد النموذج ويتحقق منه. لا يقبل إلا أوامر التسجيل، ولو المستخدم كتب أرقام
/// لازم أرقام الأمر تكون منها (أو ×1000 لتر/كيلو، أو ×250 كوباية).
Map<String, dynamic>? commandFromModel(String output, String user) {
  final m = RegExp(r'\{[^{}]*\}').firstMatch(output);
  if (m == null) return null;
  Map<String, dynamic> j;
  try {
    j = jsonDecode(m.group(0)!) as Map<String, dynamic>;
  } catch (_) {
    return null;
  }
  for (final k in ['ml', 'reps', 'sets']) {
    final v = j[k];
    if (v is double && v == v.roundToDouble()) j[k] = v.toInt();
  }
  if (!writeActions.contains(j['action']) || validateCommand(j) == null) return null;
  final said = [for (final x in RegExp(_n).allMatches(_digits(user))) double.parse(x.group(0)!)];
  if (said.isNotEmpty) {
    bool grounded(num v) => said.any((s) => v == s || v == s * 1000 || v == s * 250);
    for (final k in ['ml', 'grams', 'weight_kg', 'reps', 'sets']) {
      final v = j[k];
      if (v is! num || (k == 'sets' && v == 1) || (k == 'weight_kg' && v == 0)) continue;
      if (!grounded(v)) return null;
    }
  }
  return j;
}
