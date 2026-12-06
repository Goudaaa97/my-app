import 'package:flutter_test/flutter_test.dart';
import 'package:elhadid/data.dart';

void main() {
  test('data tables load and every day has a name', () {
    expect(E.length, greaterThanOrEqualTo(19));
    for (final plan in PLANS.values) {
      for (final d in plan) {
        expect(d.name.isNotEmpty, true);
      }
    }
    expect(BF.length, 4);
    expect(LU.length, 4);
    expect(SN.length, 4);
    expect(DN.length, 4);
    expect(FQ.length, greaterThanOrEqualTo(20));
  });
}
