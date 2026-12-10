import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/foodsearch.dart';
import 'package:gymlog/sources.dart';

void main() {
  test('GTIN validation', () {
    expect(gtinNorm('5449000000996'), '5449000000996'); // EAN-13
    expect(gtinNorm('036000291452'), '0036000291452'); // UPC-A -> EAN-13
    expect(gtinNorm('96385074'), '96385074'); // EAN-8
    expect(gtinNorm('5449000000995'), isNull); // رقم تحقق خاطئ
    expect(gtinNorm('123'), isNull);
    expect(gtinNorm('٥٤٤٩٠٠٠٠٠٠٩٩٦'), '5449000000996'); // أرقام عربية
  });

  test('Arabic normalization and numbers', () {
    expect(normAr('أَرُزّ'), normAr('ارز'));
    expect(normAr('جبنة'), normAr('جبنه'));
    expect(toNum('٧٥٫٥'), 75.5);
    expect(toNum('abc'), isNull);
  });

  test('food search: arabic, english synonym, typo', () {
    expect(searchFoods('فراخ').isNotEmpty, true);
    expect(searchFoods('chicken').isNotEmpty, true);
    expect(searchFoods('تفااح').isNotEmpty, true); // خطأ إملائي
    expect(searchFoods('xqzvw').isEmpty, true);
  });
}
