import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/anim_map.dart';
import 'package:gymlog/store.dart';

void main() {
  test('كل أنيميشن مربوط بتمرين موجود وملف موجود ومن غير تكرار', () {
    for (final a in kExerciseAnim.entries) {
      expect(BY.containsKey(a.key), true, reason: a.key);
      expect(File(a.value).existsSync(), true, reason: a.value);
    }
    expect(kExerciseAnim.values.toSet().length, kExerciseAnim.length);
  });
}
