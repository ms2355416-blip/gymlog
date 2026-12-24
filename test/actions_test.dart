import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/ai/actions.dart';
import 'package:gymlog/update.dart';

void main() {
  test('أوامر مصرية', () {
    expect(parseCommand('شربت 3 لتر مياه'), {'action': 'log_water', 'ml': 3000});
    expect(parseCommand('شربت لتر ونص ميه'), {'action': 'log_water', 'ml': 1500});
    expect(parseCommand('شربت كوبايتين مية'), {'action': 'log_water', 'ml': 500});
    expect(parseCommand('أكلت ٢٠٠ جرام فراخ'), {'action': 'add_food', 'food': 'فراخ', 'grams': 200.0});
    expect(parseCommand('سجل بنش برس بار 3 مجموعات 10 عدات 60 كيلو'), {'action': 'log_workout', 'exercise': 'بنش برس بار', 'weight_kg': 60.0, 'reps': 10, 'sets': 3});
  });

  test('الأسئلة والنفي لا تسجل', () {
    expect(parseCommand('المفروض اشرب كام لتر مياه؟'), isNull);
    expect(parseCommand('ما شربتش مياه 2 لتر'), isNull);
    expect(parseCommand('شربت 30 لتر مياه'), isNull);
    expect(parseCommand('شربت تلاتة لتر مياه'), isNull); // يروح للنموذج بدل ما يتسجل 1 لتر
  });

  test('التحقق يرفض المجهول والزائد', () {
    expect(validateCommand({'action': 'drop_db'}), isNull);
    expect(validateCommand({'action': 'log_water', 'ml': 100, 'x': 1}), isNull);
    expect(validateCommand({'action': 'log_water', 'ml': '100'}), isNull);
  });

  test('الإصدار الجديد من رابط رسمي فقط', () {
    final j = {'tag_name': 'build-7', 'name': 'b', 'body': 'x', 'html_url': 'https://github.com/a/b/releases/tag/build-7'};
    expect(parseRelease(j, 'a/b')!.code, 1007);
    expect(parseRelease({...j, 'html_url': 'https://evil.com/x.apk'}, 'a/b'), isNull);
  });
}
