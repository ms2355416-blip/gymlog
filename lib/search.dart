import 'foodsearch.dart';
import 'names.dart';
import 'store.dart';

/// بحث التمارين بأي اسم من التلاتة (أو الإنجليزي) بأي ترتيب للكلمات.
const Map<String, String> _syn = {
  'فراشه': 'فلاي', 'تفتيح': 'فلاي', 'تفتيحه': 'فلاي', 'fly': 'فلاي', 'flye': 'فلاي',
  'دمبلز': 'دمبل', 'دامبل': 'دمبل', 'dumbbell': 'دمبل',
  'باربل': 'بار', 'barbell': 'بار',
  'كيبل': 'كابل', 'cable': 'كابل',
  'برس': 'ضغط', 'بريس': 'ضغط', 'press': 'ضغط',
  'بينش': 'بنش', 'bench': 'بنش',
  'ديدليفت': 'ديدلفت', 'deadlift': 'ديدلفت',
  'اسكوات': 'سكوات', 'squat': 'سكوات', 'قرفصاء': 'سكوات', 'قرفصا': 'سكوات',
  'كرل': 'كيرل', 'curl': 'كيرل',
  'استك': 'مطاطه', 'باند': 'مطاطه', 'مطاط': 'مطاطه', 'band': 'مطاطه',
  'معصم': 'رسغ', 'بطه': 'سمانه', 'عنق': 'رقبه', 'اكتاف': 'كتف',
  'مكنه': 'اله', 'ماكينه': 'اله', 'جهاز': 'اله',
  'لانج': 'لانجز', 'lunge': 'لانجز',
  'ترايسيبس': 'ترايسبس', 'تراي': 'ترايسبس',
  'بايسبس': 'باي', 'بايسيبس': 'باي',
};
const Set<String> _stop = {'علي', 'من', 'مع', 'في', 'تمرين', 'تمارين'};

String _token(String w) {
  var t = w;
  if (t != 'بالوف' && t.length >= 5 && (t.startsWith('بال') || t.startsWith('وال'))) {
    t = t.substring(3);
  } else if (t.length >= 4 && t.startsWith('ال')) {
    t = t.substring(2);
  }
  return _syn[t] ?? t;
}

Set<String> _tokens(String s) => {
      for (final w in normAr(s).split(' '))
        if (w.isNotEmpty && !_stop.contains(w)) _token(w)
    };

/// كل أسماء التمرين: الأساسي، البديلين، والإنجليزي.
List<String> exNames(Ex e) => [e.n, ...?exAlt[e.n], e.en];

final Map<int, List<(String, Set<String>)>> _idx = {};

/// 0 = الاسم بالظبط، 1 = نفس الكلمات بترتيب تاني، 2 = كل كلمات البحث، 3 = جزء منها، null = مش مطابق.
int? _score(Ex e, String text, Set<String> q) {
  final names = _idx[e.id] ??= [for (final n in exNames(e)) (normAr(n), _tokens(n))];
  int? best;
  for (final (name, t) in names) {
    int? s;
    if (name == text) {
      s = 0;
    } else if (q.isNotEmpty && t.length == q.length && t.containsAll(q)) {
      s = 1;
    } else if (q.isNotEmpty && t.containsAll(q)) {
      s = 2;
    } else if (name.contains(text) || (q.isNotEmpty && q.every((w) => t.any((x) => x.startsWith(w))))) {
      s = 3;
    }
    if (s != null && (best == null || s < best)) best = s;
  }
  return best;
}

/// التمارين المطابقة من [pool]، الأقرب الأول. البحث الفاضي يرجّع الكل بنفس الترتيب.
List<Ex> searchEx(Iterable<Ex> pool, String query) {
  final text = normAr(query);
  if (text.isEmpty) return pool.toList();
  final q = _tokens(query);
  final hits = <(int, Ex)>[];
  for (final e in pool) {
    final s = _score(e, text, q);
    if (s != null) hits.add((s, e));
  }
  hits.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2.id - b.$2.id);
  return [for (final h in hits) h.$2];
}

final Map<String, Ex> _byName = {
  for (final e in EXS)
    for (final n in exNames(e)) normAr(n): e
};

/// التمرين اللي [name] هو أحد أسمائه بالظبط.
Ex? exByName(String name) => BY[name] ?? _byName[normAr(name)];
