import 'package:flutter_test/flutter_test.dart';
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
}
