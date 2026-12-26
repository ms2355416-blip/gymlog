import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../foodsearch.dart' show normAr;

const searchUrl = String.fromEnvironment('SEARCH_URL');

class Source {
  final String title, url, text;
  Source(this.title, this.url, this.text);
}

class Book {
  final String title, author, url, about;
  Book(this.title, this.author, this.url, this.about);
}

/// قرار بقواعد ثابتة، من غير النموذج.
({bool web, bool book}) decide(String q) {
  final n = normAr(q);
  bool has(List<String> w) => w.any((x) => n.contains(normAr(x)));
  return (
    web: has(['ابحث', 'أحدث', 'أخبار', 'مصدر', 'مصادر', 'دراسة', 'دراسات', 'أبحاث']),
    book: n.split(' ').any(const {'كتاب', 'كتب', 'الكتاب', 'الكتب', 'بكتاب', 'مراجع'}.contains) || has(['بعمق', 'عايز أتعلم']),
  );
}

// كلمة عربية ← كلمات يُقبل بها الكتاب
const _topics = {
  'تضخيم': ['hypertrophy', 'muscle', 'تضخيم', 'العضلات'],
  'عضل': ['muscle', 'strength', 'العضلات'],
  'قوة': ['strength training', 'تدريب القوة'],
  'تغذية': ['nutrition', 'تغذية'],
  'بروتين': ['protein', 'nutrition', 'بروتين'],
  'تخسيس': ['fat loss', 'weight loss', 'إنقاص الوزن'],
  'لياقة': ['fitness', 'exercise', 'اللياقة'],
  'تمرين': ['exercise', 'training', 'التمرين'],
  'تعافي': ['recovery', 'sleep', 'التعافي'],
};

List<String> topicOf(String q) {
  final n = normAr(q);
  for (final e in _topics.entries) {
    if (n.contains(normAr(e.key))) return e.value;
  }
  return const [];
}

/// من 100. البيانات الناقصة أو الموضوع البعيد = صفر.
int scoreBook(Map info, List<String> topic) {
  final title = normAr('${info['title'] ?? ''} ${info['subtitle'] ?? ''}').toLowerCase();
  final about = normAr('${info['description'] ?? ''}').toLowerCase();
  final authors = info['authors'];
  if (title.trim().isEmpty || about.length < 80 || info['infoLink'] == null || authors is! List || authors.isEmpty) return 0;
  final keys = topic.map((k) => normAr(k).toLowerCase()).toList();
  const domain = ['exercise', 'training', 'fitness', 'muscle', 'nutrition', 'sport', 'strength', 'تمرين', 'تدريب', 'رياض', 'تغذي', 'عضل', 'لياق'];
  if (!domain.any((d) => title.contains(normAr(d)) || about.contains(normAr(d)))) return 0;
  final inTitle = keys.any(title.contains);
  if (!inTitle && !keys.any(about.contains)) return 0;
  return (inTitle ? 50 : 25) + (keys.where(about.contains).isNotEmpty ? 20 : 0) + (about.length >= 200 ? 15 : 8) + 15;
}

final _cache = <String, Object?>{};

Future<Book?> findBook(String q) async {
  final topic = topicOf(q);
  if (topic.isEmpty) return null;
  final key = 'b:${topic.first}';
  if (_cache.containsKey(key)) return _cache[key] as Book?;
  final r = await http.get(Uri.https('www.googleapis.com', '/books/v1/volumes', {'q': topic.first, 'maxResults': '8', 'printType': 'books'})).timeout(const Duration(seconds: 8));
  if (r.statusCode != 200) throw Exception('books ${r.statusCode}');
  Book? best;
  var top = 74;
  for (final x in (jsonDecode(utf8.decode(r.bodyBytes))['items'] as List? ?? [])) {
    final i = x['volumeInfo'] as Map;
    final s = scoreBook(i, topic);
    if (s > top) {
      top = s;
      best = Book('${i['title']}', (i['authors'] as List).join('، '), '${i['infoLink']}'.replaceFirst('http:', 'https:'), '${i['description']}');
    }
  }
  _cache[key] = best;
  return best;
}

Future<List<Source>> searchWeb(String q) async {
  if (searchUrl.isEmpty) throw Exception('no search url');
  final key = 'w:${normAr(q)}';
  if (_cache[key] != null) return _cache[key] as List<Source>;
  final r = await http.post(Uri.parse(searchUrl), headers: {'content-type': 'application/json'}, body: jsonEncode({'q': q})).timeout(const Duration(seconds: 10));
  if (r.statusCode != 200) throw Exception('search ${r.statusCode}');
  final out = [
    for (final x in (jsonDecode(utf8.decode(r.bodyBytes))['results'] as List))
      if ('${x['url']}'.startsWith('https://') && '${x['content']}'.length > 80) Source('${x['title']}', '${x['url']}', '${x['content']}')
  ].take(3).toList();
  if (out.isNotEmpty) _cache[key] = out;
  return out;
}

Future<T?> timed<T>(String name, Future<T> Function() f) async {
  final w = Stopwatch()..start();
  try {
    return await f();
  } catch (e) {
    debugPrint('$name: $e');
    return null;
  } finally {
    debugPrint('time $name ${w.elapsedMilliseconds}ms');
  }
}

/// يمنع النموذج من اختلاق روابط أو أرقام مراجع.
String cleanAnswer(String s, int sources) => s
    .replaceAll(RegExp(r'https?://\S+|www\.\S+'), '')
    .replaceAllMapped(RegExp(r'\[(\d+)\]'), (m) {
  final n = int.parse(m[1]!);
  return n >= 1 && n <= sources ? m[0]! : '';
}).trim();
