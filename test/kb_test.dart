import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/ai/actions.dart';
import 'package:gymlog/ai/knowledge.dart';
import 'package:gymlog/data.dart';
import 'package:gymlog/data2.dart';
import 'package:gymlog/glossary.dart';
import 'package:gymlog/store.dart';

dynamic kb(String n) => jsonDecode(File('assets/kb/$n.json').readAsStringSync());

void main() {
  test('ملفات JSON مطابقة لبيانات التطبيق', () {
    final ex = kb('exercises')['exercises'] as List;
    expect([for (final e in ex) e['name']], [for (final e in EXS) e.n]);
    final foods = kb('foods') as List;
    expect([for (final f in foods) '${f['name']}|${f['per_100g']['kcal']}|${f['per_100g']['protein']}'], [for (final f in FOODS) '${f['n']}|${f['k']}|${f['p']}']);
    expect([for (final x in kb('info') as List) [x['title'], x['text']]], [...learnData, ...learnMore]);
    expect([for (final x in kb('terms') as List) [x['title'], x['text']]], glossary);
    final pat = kb('exercises')['patterns'] as Map;
    expect(pat.keys.toSet(), PT.keys.toSet());
    for (final k in PT.keys) {
      expect(pat[k]['steps'], PT[k]!.steps);
      expect(pat[k]['mistakes'], PT[k]!.mist);
    }
  });

  test('البحث يرتّب بالعنوان', () {
    final docs = <Map<String, dynamic>>[
      {'title': 'النوم والاستشفاء', 'text': 'x'},
      {'title': 'الكارديو', 'text': 'y'}
    ];
    expect(Knowledge.rank(docs, 'ايه أهمية النوم؟').single['title'], 'النوم والاستشفاء');
  });

  test('رد النموذج يتفلتر', () {
    expect(looksLikeLog('اتغديت 200 جرام رز'), true);
    expect(looksLikeLog('هل شربت كفاية؟'), false);
    expect(commandFromModel('```{"action":"add_food","food":"رز","grams":200}```', 'اتغديت 200 جرام رز'), isNotNull);
    expect(commandFromModel('{"action":"add_food","food":"رز","grams":500}', 'اتغديت 200 جرام رز'), isNull); // رقم مخترع
    expect(commandFromModel('{"action":"log_water","ml":750}', 'شربت تلات ارباع لتر'), isNotNull);
    expect(commandFromModel('{"action":"get_daily_summary"}', 'سجل'), isNull);
  });
}
