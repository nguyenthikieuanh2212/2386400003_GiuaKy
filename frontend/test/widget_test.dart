import 'package:flutter_test/flutter_test.dart';
import 'package:toeic_student/main.dart';

void main() {
  test('JSON record conversion', () {
    expect(records([{'id':1}]).first['id'],1);
  });
}
