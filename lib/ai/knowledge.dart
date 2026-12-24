import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../foodsearch.dart' show normAr;

/// بحث في المعلومات والمصطلحات (JSON) لتأريض ردود النموذج.
/// أرقام الأطعمة بيحسبها التطبيق نفسه ولا تُمرَّر للنموذج.
class Knowledge {
  List<Map<String, dynamic>>? _docs;

  static const _skip = {'ايه', 'هو', 'هي', 'في', 'من', 'عن', 'ازاي', 'يعني', 'اللي', 'ده', 'دي', 'انا', 'على', 'علي'};

  static List<String> _words(String s) => [
        for (final w in normAr(s).split(' '))
          if (w.length > 1 && !_skip.contains(w)) (w.length > 3 && w.startsWith('ال')) ? w.substring(2) : w
      ];

  static List<Map<String, dynamic>> rank(List<Map<String, dynamic>> docs, String query, {int limit = 2}) {
    final q = _words(query).toSet();
    final scored = <(int, Map<String, dynamic>)>[];
    for (final d in docs) {
      final title = _words('${d['title']}').toSet(), body = _words('${d['text']}').toSet();
      var score = 0;
      for (final w in q) {
        if (title.contains(w)) {
          score += 3;
        } else if (body.contains(w)) {
          score += 1;
        }
      }
      if (score >= 2) scored.add((score, d));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final s in scored.take(limit)) s.$2];
  }

  /// null لو مفيش حاجة قريبة من السؤال.
  Future<String?> context(String query) async {
    try {
      _docs ??= [
        for (final f in ['info', 'terms']) ...(jsonDecode(await rootBundle.loadString('assets/kb/$f.json')) as List).cast<Map<String, dynamic>>()
      ];
      final r = rank(_docs!, query);
      if (r.isEmpty) return null;
      final t = r.map((d) => '${d['title']}: ${d['text']}').join('\n');
      return t.length > 1500 ? t.substring(0, 1500) : t;
    } catch (_) {
      return null;
    }
  }
}

final knowledge = Knowledge();
