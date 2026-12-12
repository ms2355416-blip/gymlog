import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/bulk.dart';

void main() {
  test('أرقام بالترتيب', () {
    final p = parseLine('عيش بلدي 270 9 55 1.5 5')!;
    expect(p.ok, true);
    expect(p.name, 'عيش بلدي');
    expect([p.k, p.p, p.c, p.f, p.fi], [270, 9, 55, 1.5, 5]);
  });

  test('كلمات مع اسم صريح', () {
    final p = parseLine('بيض مسلوق: سعرات 155 بروتين 13 كارب 1.1 دهون 11')!;
    expect(p.ok, true);
    expect(p.name, 'بيض مسلوق');
    expect([p.k, p.p, p.c, p.f], [155, 13, 1.1, 11]);
  });

  test('رموز وأساس مختلف وتصنيف', () {
    final p = parseLine('واي بروتين *120 +24 /3 -1.5 @30 #مكملات')!;
    expect(p.ok, true);
    expect(p.name, 'واي بروتين');
    expect(p.cat, 'مكملات');
    expect(p.toFood()['k'], closeTo(400, 0.01));
    expect(p.toFood()['p'], closeTo(80, 0.01));
  });

  test('إنجليزي من جوجل', () {
    final p = parseLine('Greek yogurt - calories 59, protein 10g, carbs 3.6g, fat 0.4g')!;
    expect(p.ok, true);
    expect(p.name, 'Greek yogurt');
    expect([p.k, p.p, p.c, p.f], [59, 10, 3.6, 0.4]);
  });

  test('الرقم قبل الكلمة', () {
    final p = parseLine('تونة 130 سعرات 29 بروتين 0 كارب 1 دهون')!;
    expect(p.ok, true);
    expect(p.name, 'تونة');
    expect([p.k, p.p, p.c, p.f], [130, 29, 0, 1]);
  });

  test('أرقام عربية وأساس بالجرام', () {
    final p = parseLine('بسكويت ٥٠ جم ٢٥٠ ٤ ٣٠ ١٠')!;
    expect(p.ok, true);
    expect(p.basis, 50);
    expect(p.toFood()['k'], closeTo(500, 0.01));
  });

  test('أخطاء', () {
    expect(parseLine('270 9 55 1')!.ok, false); // بدون اسم
    expect(parseLine('زيت 1500 0 0 0')!.ok, false); // سعرات غير منطقية
    expect(parseLine('   '), isNull);
  });
}
