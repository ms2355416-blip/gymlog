import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/adapt.dart';
import 'package:gymlog/store.dart';

Map _set({bool done = false, double w = 40}) => {'k': '1', 'w': w, 'r': 10, 'done': done, 'skip': false, 'ty': 'n', 'rev': 0};
Map<String, dynamic> _ex(String n, {int done = 0, int sets = 3}) => <String, dynamic>{'n': n, 'rest': 90, 'skipped': false, 'ss': false, 'note': '', 'sets': <Map>[for (var i = 0; i < sets; i++) _set(done: i < done)]};

void main() {
  test('البدائل نفس العضلة ونوع الحركة', () {
    final cur = BY['ليج اكستنشن']!;
    final l = busyAlternatives(cur, {});
    expect(l, isNotEmpty);
    expect(l.every((e) => e.pri == cur.pri && e.pt == cur.pt && e.n != cur.n), true);
  });

  test('التبديل ما بينقلش المجموعات المنفذة للبديل', () {
    final exs = <Map>[_ex('ليج اكستنشن', done: 1)];
    final i = swapExercise(exs, 0, 'سكوات بار', []);
    expect(i, 1);
    expect((exs[0]['sets'] as List).length, 1);
    expect(exs[0]['n'], 'ليج اكستنشن');
    expect((exs[1]['sets'] as List).length, 2);
  });

  test('الوقت القليل بيقلل وبيرجع زي ما كان', () {
    final exs = <Map>[for (var i = 0; i < 6; i++) _ex('سكوات بار')];
    final before = remainingSeconds(exs);
    fitTime(exs, 20);
    expect(remainingSeconds(exs), lessThanOrEqualTo(20 * 60));
    restorePlan(exs);
    expect(remainingSeconds(exs), before);
  });

  test('التخفيض بعد الانقطاع مش بيتراكم', () {
    final exs = <Map>[_ex('سكوات بار')];
    comeback(exs, .8);
    comeback(exs, .8);
    expect((exs[0]['sets'] as List).first['w'], 32.5);
    restorePlan(exs);
    expect((exs[0]['sets'] as List).first['w'], 40);
  });

  test('وجع الركبة بيتخطى السكوات ويسيب الباي', () {
    final exs = <Map>[_ex('سكوات بار'), _ex('باي دمبل')];
    expect(avoidArea(exs, 'knee'), ['سكوات بار']);
    expect(exs[1]['skipped'], false);
  });
}
