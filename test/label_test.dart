import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/label.dart';

void main() {
  test('جدول بعمودين (لكل 100 جم / لكل حصة)', () {
    final d = parseLabel([
      'Nutrition Facts',
      'Per 100 g Per serving (30 g)',
      'Energy 1046 kJ / 250 kcal 75 kcal',
      'Fat 10 g 3 g',
      'of which saturates 4 g 1.2 g',
      'Carbohydrate 30 g 9 g',
      'of which sugars 5 g 1.5 g',
      'Fibre 2 g 0.6 g',
      'Protein 8 g 2.4 g',
      'Salt 0.5 g',
    ]);
    expect(d.v['k'], [250, 75]);
    expect(d.v['f'], [10, 3]);
    expect(d.v['c'], [30, 9]);
    expect(d.v['su'], [5, 1.5]);
    expect(d.v['fi'], [2, 0.6]);
    expect(d.v['p'], [8, 2.4]);
    expect(d.firstIs100, true);
    expect(d.serving, 30);
  });

  test('كيلوجول فقط يتحول مع تنبيه', () {
    final d = parseLabel(['Energy 837 kJ', 'Protein 5 g', 'Carbohydrate 20 g', 'Fat 3 g']);
    expect(d.v['k']!.first, closeTo(200, 1));
    expect(d.notes, isNotEmpty);
  });

  test('الدهون المشبعة والصوديوم ما بتدخلش في الدهون', () {
    final d = parseLabel(['Saturated Fat 4 g', 'Sodium 400 mg', 'Total Fat 12 g']);
    expect(d.v['f'], [12]);
  });
}
