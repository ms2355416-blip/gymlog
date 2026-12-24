import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';
import 'data2.dart';
import 'foodsearch.dart' show registerCustomFoods;

String iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String today() => iso(DateTime.now());
double num0(dynamic v) => v is num ? v.toDouble() : 0.0;

class Ex {
  final int id, lv;
  final String n, en, eq, pt, pri, cat;
  final List<String> sec;
  Ex(this.id, this.n, this.en, this.eq, this.pt, this.pri, this.sec, this.lv, this.cat);
}

final List<Ex> EXS = () {
  final out = <Ex>[];
  final a = rawEx.trim().split('\n');
  for (var i = 0; i < a.length; i++) {
    final p = a[i].split('|');
    out.add(Ex(out.length, p[0], i < enEx.length ? enEx[i] : p[0], p[1], p[2], p[3], p[4].isEmpty ? <String>[] : p[4].split(','), int.parse(p[5]), ''));
  }
  for (final l in rawEx2.trim().split('\n')) {
    final p = l.split('|');
    out.add(Ex(out.length, p[1], p[0], p[2], p[3], p[4], p[5].isEmpty ? <String>[] : p[5].split(','), int.parse(p[6]), p.length > 7 ? p[7] : ''));
  }
  for (final l in rawEx3.trim().split('\n')) {
    final p = l.split('|');
    out.add(Ex(out.length, p[1], p[0], p[2], p[3], p[4], p[5].isEmpty ? <String>[] : p[5].split(','), int.parse(p[6]), p.length > 7 ? p[7] : ''));
  }
  return out;
}();
final Map<String, Ex> BY = {for (final e in EXS) e.n: e};
final List<Map<String, dynamic>> FOODS = ('${rawFood.trim()}\n${rawFood2.trim()}\n${rawFood3.trim()}').split('\n').map((l) {
  final a = l.split('|');
  return <String, dynamic>{
    'n': a[0], 'cat': a[1], 'src': 'قاعدة التطبيق المحلية', 'k': double.parse(a[2]), 'p': double.parse(a[3]),
    'c': double.parse(a[4]), 'f': double.parse(a[5]), 'fi': double.parse(a[6])
  };
}).toList();
final List<String> foodCats = ['الكل', ...FOODS.map((f) => f['cat'] as String).toSet()];

class Store extends ChangeNotifier {
  late SharedPreferences sp;
  int changedAt = 0;
  Map<String, dynamic> db = {};
  int tab = 0, wseg = 0, nseg = 0;
  String curEx = '';

  Map<String, dynamic> _def() => {
        'sets': [], 'body': [], 'meas': [], 'food': [], 'fav': [], 'draft': [], 'photos': [],
        'supp': {}, 'xs': [], 'water': {}, 'routines': [], 'sleep': {}, 'steps': {}, 'savedMeals': [], 'products': {}, 'reports': [], 'skips': {}, 'customFoods': [], 'programs': [], 'sessions': [], 'live': null, 'onboarded': false,
        'goals': {'kcal': 2500, 'p': 150, 'c': 280, 'f': 70, 'w': 3000},
        'plan': null, 'favEx': [], 'weekGoal': 4, 'theme': 0
      };

  static const _key = 'gymlog.v4';
  bool loadError = false;
  Timer? _saveT;

  Future<void> init() async {
    sp = await SharedPreferences.getInstance();
    final d = _def();
    final s = sp.getString(_key);
    if (s != null) {
      try {
        final o = jsonDecode(s) as Map<String, dynamic>;
        o.forEach((k, v) {
          d[k] = v;
        });
      } catch (_) {
        // البيانات تالفة: احتفظ بنسخة قبل أن يكتب التطبيق فوقها
        loadError = true;
        await sp.setString('$_key.corrupt', s);
      }
    }
    db = d;
    registerCustomFoods();
    // مستخدم قديم عنده بيانات: لا نعرض له الـ Onboarding
    if (d['onboarded'] != true && ((d['sets'] as List).isNotEmpty || (d['food'] as List).isNotEmpty)) d['onboarded'] = true;
  }

  // حفظ مؤجّل 300ms: يدمج التعديلات المتتالية ويمنع إبطاء الواجهة
  void touch() {
    changedAt = DateTime.now().millisecondsSinceEpoch;
    _saveT?.cancel();
    _saveT = Timer(const Duration(milliseconds: 300), flush);
    notifyListeners();
  }

  // حفظ مؤجّل بدون إعادة بناء كل الشاشات (للكتابة السريعة أثناء التمرين)
  void saveQuiet() {
    changedAt = DateTime.now().millisecondsSinceEpoch;
    _saveT?.cancel();
    _saveT = Timer(const Duration(milliseconds: 400), flush);
  }

  /// true فقط لو الكتابة نجحت.
  Future<bool> flush() async {
    _saveT?.cancel();
    try {
      return await sp.setString(_key, jsonEncode(db));
    } catch (_) {
      return false;
    }
  }

  void go(int t, {int? w, int? n}) {
    tab = t;
    if (w != null) wseg = w;
    if (n != null) nseg = n;
    notifyListeners();
  }

  List get sets => db['sets'] as List;
  List get foods => db['food'] as List;
  Map get goals => db['goals'] as Map;

  int streak() {
    final d = sets.map((s) => s['date'] as String).toSet();
    var n = 0;
    var t = DateTime.now();
    if (!d.contains(iso(t))) t = t.subtract(const Duration(days: 1));
    while (d.contains(iso(t))) {
      n++;
      t = t.subtract(const Duration(days: 1));
    }
    return n;
  }

  void water(int n) {
    final m = db['water'] as Map;
    final t = today();
    final v = (num0(m[t]) + n).clamp(0, 100000).toInt();
    m[t] = v;
    HapticFeedback.selectionClick();
    touch();
  }

  // قيم يومية (نوم/خطوات): خريطة تاريخ -> رقم
  double dayVal(String key, [String? d]) => num0((db[key] as Map)[d ?? today()]);
  void setDayVal(String key, double v) {
    (db[key] as Map)[today()] = v;
    touch();
  }

  // تسجيل الوزن: يحدّث قيمة اليوم بدل إضافة سطر مكرر
  void logWeight(double kg) {
    final l = db['body'] as List;
    final i = l.indexWhere((x) => x['date'] == today());
    if (i >= 0) {
      l[i] = {'date': today(), 'kg': kg};
    } else {
      l.add({'date': today(), 'kg': kg});
    }
    touch();
  }

  double waterToday() => num0((db['water'] as Map)[today()]);

  int get themeIdx => num0(db['theme']).toInt().clamp(0, 2).toInt();

  int bestStreak() {
    final ds = sets.map((s) => s['date'] as String).toSet().toList()..sort();
    var best = 0, cur = 0;
    DateTime? prev;
    for (final d in ds) {
      final dt = DateTime.parse(d);
      if (prev != null && (dt.difference(prev).inHours / 24).round() == 1) {
        cur++;
      } else {
        cur = 1;
      }
      if (cur > best) best = cur;
      prev = dt;
    }
    return best;
  }

  // عدد الأيام من آخر مرة اتدرّبت فيها كل عضلة (null = عمرك ما دربتها)
  Map<String, int?> muscleDays() {
    final now = DateTime.now();
    final t0 = DateTime(now.year, now.month, now.day);
    final out = <String, int?>{};
    for (final s in sets) {
      final e = BY[s['ex']];
      if (e == null) continue;
      final d = (t0.difference(DateTime.parse(s['date'] as String)).inHours / 24).round();
      final o = out[e.pri];
      if (o == null || d < o) out[e.pri] = d;
    }
    return out;
  }

  double volumeOn(String date) =>
      sets.where((s) => s['date'] == date).fold(0.0, (a, s) => a + num0(s['w']) * num0(s['r']));
}

final store = Store();
