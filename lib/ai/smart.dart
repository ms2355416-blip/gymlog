import 'dart:async';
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

const _blocked = ['reddit.com', 'quora.com', 'pinterest.com', 'tiktok.com', 'facebook.com', 'instagram.com', 'youtube.com', 'x.com', 'twitter.com'];
const _trusted = ['nhs.uk', 'mayoclinic.org', 'acsm.org', 'nsca.com', 'clevelandclinic.org', 'examine.com'];
const _official = ['who.int', 'nih.gov', 'cochranelibrary.com', 'cochrane.org', 'bmj.com', 'thelancet.com', 'springer.com', 'frontiersin.org'];

/// جودة المصدر من اسم الموقع: 3 رسمي أو بحثي، 2 جهة معروفة، 1 عام، 0 مستبعد.
int sourceTier(String url) {
  final h = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  bool on(List<String> l) => l.any((d) => h == d || h.endsWith('.$d'));
  if (h.isEmpty || on(_blocked)) return 0;
  if (on(_official) || h.endsWith('.gov') || h.endsWith('.edu') || h.contains('.gov.') || h.contains('.edu.') || h.contains('.ac.')) return 3;
  return on(_trusted) ? 2 : 1;
}

String tierName(int t) => t == 3 ? 'رسمي أو بحثي' : (t == 2 ? 'جهة معروفة' : 'موقع عام');

enum SearchState { ok, empty, offline, failed, notSet }

Future<({SearchState state, List<Source> sources})> searchWeb(String q, {http.Client? client, String url = searchUrl}) async {
  const none = <Source>[];
  if (url.isEmpty) return (state: SearchState.notSet, sources: none);
  final key = 'w:${normAr(q)}';
  if (_cache[key] != null) return (state: SearchState.ok, sources: _cache[key] as List<Source>);
  final c = client ?? http.Client();
  try {
    final r = await c.post(Uri.parse(url), headers: {'content-type': 'application/json'}, body: jsonEncode({'q': q})).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return (state: SearchState.failed, sources: none);
    final all = [
      for (final x in (jsonDecode(utf8.decode(r.bodyBytes))['results'] as List))
        if ('${x['url']}'.startsWith('https://') && '${x['content']}'.length > 80 && sourceTier('${x['url']}') > 0) Source('${x['title']}', '${x['url']}', '${x['content']}')
    ];
    // ترتيب ثابت: الأعلى جودة الأول، ومع التساوي ترتيب محرك البحث
    final out = [for (var t = 3; t > 0; t--) ...all.where((s) => sourceTier(s.url) == t)].take(3).toList();
    if (out.isEmpty) return (state: SearchState.empty, sources: none);
    _cache[key] = out;
    return (state: SearchState.ok, sources: out);
  } on http.ClientException {
    return (state: SearchState.offline, sources: none);
  } on TimeoutException {
    return (state: SearchState.failed, sources: none);
  } catch (_) {
    return (state: SearchState.failed, sources: none);
  } finally {
    if (client == null) c.close();
  }
}

String _digits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(ar[i], '$i');
  }
  return s.replaceAll('٫', '.');
}

/// فحص محدود: أرقام في الإجابة مش موجودة في أي مصدر، أو إجابة من غير استشهاد.
/// ما بيتأكدش من المعنى.
String supportWarning(String answer, List<Source> src) {
  if (src.isEmpty || answer.isEmpty) return '';
  final numRe = RegExp(r'\d+(?:\.\d+)?');
  final known = {for (final s in src) ...numRe.allMatches(_digits('${s.title} ${s.text}')).map((m) => m[0]!)};
  final body = _digits(answer.replaceAll(RegExp(r'\[\d+\]'), ''));
  final missing = numRe.allMatches(body).map((m) => m[0]!).where((n) => n.length > 1 && !known.contains(n)).toSet();
  if (missing.isNotEmpty) return 'تنبيه: الأرقام دي مش موجودة في المصادر: ${missing.join('، ')}.';
  if (!RegExp(r'\[\d+\]').hasMatch(answer)) return 'تنبيه: الإجابة مش مربوطة بمصدر محدد، راجع المصادر.';
  return '';
}

// الكروت بتتحفظ جوه نص الرسالة نفسه، من غير تغيير في قاعدة البيانات.
const _mark = '\u0001';

String encodeMsg(String text, List<Source> src, Book? book) {
  if (src.isEmpty && book == null) return text;
  return '$text$_mark${jsonEncode({
        's': [for (final s in src) [s.title, s.url]],
        if (book != null) 'b': [book.title, book.author, book.url, book.about.length > 300 ? book.about.substring(0, 300) : book.about],
      })}';
}

({String text, List<Source> sources, Book? book}) decodeMsg(String raw) {
  final i = raw.indexOf(_mark);
  if (i < 0) return (text: raw, sources: const <Source>[], book: null);
  final text = raw.substring(0, i);
  try {
    final m = jsonDecode(raw.substring(i + 1)) as Map;
    final b = m['b'] as List?;
    return (
      text: text,
      sources: [for (final s in m['s'] as List) Source('${s[0]}', '${s[1]}', '')],
      book: b == null ? null : Book('${b[0]}', '${b[1]}', '${b[2]}', '${b[3]}'),
    );
  } catch (_) {
    return (text: text, sources: const <Source>[], book: null);
  }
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
