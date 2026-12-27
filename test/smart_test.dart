import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gymlog/ai/smart.dart';

void main() {
  test('decision', () {
    expect(decide('ازاي اعمل سكوات'), (web: false, book: false));
    expect(decide('ايه احدث دراسات التضخيم').web, true);
    expect(decide('اكتبلي جدول').book, false);
    expect(decide('رشحلي كتاب عن التغذية').book, true);
  });
  test('books', () {
    final ok = {'title': 'Muscle Hypertrophy', 'authors': ['A'], 'infoLink': 'x', 'description': 'Resistance training for muscle growth. ' * 6};
    expect(scoreBook(ok, topicOf('تضخيم')), greaterThanOrEqualTo(75));
    expect(scoreBook({...ok, 'authors': []}, topicOf('تضخيم')), 0);
    expect(scoreBook({...ok, 'title': 'Cooking', 'description': 'A story about a family kitchen. ' * 8}, topicOf('تضخيم')), 0);
  });
  test('no invented links', () => expect(cleanAnswer('تمام [1] [7] https://a.b', 1), 'تمام [1]'));
  test('source quality', () {
    expect(sourceTier('https://pubmed.ncbi.nlm.nih.gov/1'), 3);
    expect(sourceTier('https://www.nhs.uk/a'), 2);
    expect(sourceTier('https://blog.example.com/a'), 1);
    expect(sourceTier('https://www.reddit.com/r/fitness'), 0);
    expect(sourceTier('https://notreddit.com/a'), 1);
  });
  test('search failures', () async {
    Future<SearchState> run(String q, MockClient c) async => (await searchWeb(q, client: c, url: 'https://s.test')).state;
    expect(await run('a1', MockClient((_) async => http.Response('', 502))), SearchState.failed);
    expect(await run('a2', MockClient((_) async => throw http.ClientException('net'))), SearchState.offline);
    expect(await run('a3', MockClient((_) async => http.Response('{"results":[]}', 200))), SearchState.empty);
  });
  test('unsupported numbers are flagged', () {
    final s = [Source('t', 'https://a.gov', 'Protein intake of 1.6 g per kg')];
    expect(supportWarning('حوالي 1.6 جم [1]', s), '');
    expect(supportWarning('حوالي 45 جم [1]', s), contains('45'));
    expect(supportWarning('كتير', s), isNotEmpty);
  });
  test('cards survive saving', () {
    final d = decodeMsg(encodeMsg('رد', [Source('t', 'https://a.gov', 'x')], Book('b', 'a', 'https://b', 'about')));
    expect(d.text, 'رد');
    expect(d.sources.single.url, 'https://a.gov');
    expect(d.book!.title, 'b');
    expect(decodeMsg('قديمة').text, 'قديمة');
  });
}
