import 'package:flutter_test/flutter_test.dart';

import 'package:elhadid/store.dart';

Map<String, dynamic> s(String w) => {'w': w, 'r': '', 'd': 0};

void main() {
  test('بيشيل المجموعة اللي في النص', () {
    final out = dropSetAt([s('50'), s('55'), s('60')], 1);
    expect(out.map((x) => x['w']).toList(), ['50', '60']);
  });

  test('بيشيل أول مجموعة', () {
    final out = dropSetAt([s('50'), s('55'), s('60')], 0);
    expect(out.map((x) => x['w']).toList(), ['55', '60']);
  });

  test('بيشيل آخر مجموعة', () {
    final out = dropSetAt([s('50'), s('55'), s('60')], 2);
    expect(out.map((x) => x['w']).toList(), ['50', '55']);
  });

  test('مش بيخلي التمرين من غير مجموعات', () {
    final out = dropSetAt([s('50')], 0);
    expect(out.length, 1);
  });

  test('رقم برّه المدى مش بيعمل حاجة', () {
    final src = [s('50'), s('55')];
    expect(dropSetAt(src, -1).length, 2);
    expect(dropSetAt(src, 5).length, 2);
  });

  test('القايمة الأصلية مش بتتغيّر', () {
    final src = [s('50'), s('55'), s('60')];
    dropSetAt(src, 1);
    expect(src.length, 3);
  });

  test('٤ مجموعات: يشيل واحدة ويسيب ٣', () {
    final out = dropSetAt([s('40'), s('45'), s('50'), s('55')], 3);
    expect(out.length, 3);
    expect(out.last['w'], '50');
  });

  test('الترتيب بيفضل زي ما هو', () {
    final out = dropSetAt([s('40'), s('45'), s('50'), s('55')], 0);
    expect(out.map((x) => x['w']).toList(), ['45', '50', '55']);
  });
}
