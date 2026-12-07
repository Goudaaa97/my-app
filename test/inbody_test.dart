import 'package:flutter_test/flutter_test.dart';
import 'package:elhadid/data.dart';

void main() {
  Map<String, dynamic> base() => <String, dynamic>{
        'sex': 'm',
        'age': 28,
        'w': 85,
        'h': 176,
        'act': '1.375',
        'goal': 'recomp',
        'ib': {'d': '2026-12-01', 'w': 85.0, 'bf': 20.0, 'lbm': 68.0, 'bmr': 1800.0},
      };

  test('InBody report switches the calculation to Katch-McArdle', () {
    final withIb = calc(base());
    expect(withIb.ib, true);
    expect(withIb.tdee, closeTo(1800.0 * 1.375, 0.01));
    // protein and fat come off lean body mass, not body weight
    expect(withIb.p, closeTo(68.0 * 2.4, 0.01));
    expect(withIb.f, closeTo((68.0 * 0.9) > (withIb.t * 0.25 / 9) ? 68.0 * 0.9 : withIb.t * 0.25 / 9, 0.01));
  });

  test('missing InBody BMR falls back to 370 + 21.6 * lean mass', () {
    final P = base()..['ib'] = {'d': '2026-12-01', 'w': 85.0, 'bf': 20.0, 'lbm': 68.0};
    final k = calc(P);
    expect(k.ib, true);
    expect(k.tdee, closeTo((370 + 21.6 * 68.0) * 1.375, 0.01));
  });

  test('ibOff goes back to Mifflin-St Jeor on body weight', () {
    final P = base()..['ibOff'] = true;
    final k = calc(P);
    expect(k.ib, false);
    expect(k.tdee, closeTo((10 * 85 + 6.25 * 176 - 5 * 28 + 5) * 1.375, 0.01));
    expect(k.p, closeTo(85 * 2.2, 0.01));
  });

  test('a report without lean mass is ignored', () {
    final P = base()..['ib'] = {'d': '2026-12-01', 'w': 85.0, 'bf': 20.0};
    expect(calc(P).ib, false);
  });
}
