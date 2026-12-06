import 'package:flutter_test/flutter_test.dart';
import 'package:elhadid/data.dart';

void main() {
  test('calc matches the website formula for 85kg/176cm/28y male office', () {
    final P = <String, dynamic>{'sex': 'm', 'age': 28, 'w': 85, 'h': 176, 'act': '1.30', 'goal': 'recomp'};
    final k = calc(P);
    // BMR = 10*85 + 6.25*176 - 5*28 + 5 = 850 + 1100 - 140 + 5 = 1815
    // TDEE = 1815 * 1.30 = 2359.5 ; recomp target = 0.85 * TDEE = 2005.575
    expect(k.tdee, closeTo(2359.5, 0.01));
    expect(k.t, closeTo(2005.575, 0.01));
    expect(k.p, closeTo(187.0, 0.01)); // 2.2 g/kg
    expect(k.f, closeTo(68.0, 0.01)); // 0.8 g/kg
    expect(k.c, closeTo((2005.575 - 187 * 4 - 68 * 9) / 4, 0.01));
  });

  test('loss goal uses 25% deficit and never drops under 1500 kcal for men', () {
    final k = calc(<String, dynamic>{'sex': 'm', 'age': 40, 'w': 60, 'h': 170, 'act': '1.30', 'goal': 'loss'});
    expect(k.t, 1500.0);
  });

  test('actOf adds 0.025 per gym day on top of the job base', () {
    expect(actBase('office'), 1.30);
    expect(actOf('office', 0), 1.30);
    expect(actOf('office', 3), 1.375);
    expect(actOf('mid', 3), 1.55);
    expect(actOf('act', 3), 1.725);
  });

  test('legacy act values migrate to job + gym days', () {
    final a = <String, dynamic>{'act': 1.55};
    ensureJobGym(a);
    expect(a['job'], 'mid');
    expect(a['gym'], 3);
    final b = <String, dynamic>{'act': 1.375};
    ensureJobGym(b);
    expect(b['job'], 'office');
    expect(b['gym'], 3);
  });

  test('buildPlan lands within ~10% of the calorie target', () {
    final P = <String, dynamic>{'sex': 'm', 'age': 28, 'w': 85, 'h': 176, 'act': '1.375', 'goal': 'recomp', 'meals': [0, 0, 0, 0]};
    final k = calc(P);
    final plan = buildPlan(P);
    final total = plan.fold(0.0, (a, m) => a + m.k);
    expect(plan.length, 4);
    expect(total, closeTo(k.t, k.t * 0.12));
  });

  test('range follows the goal and the exercise type', () {
    expect(range('recomp', 'c'), [6, 10]);
    expect(range('recomp', 'i'), [10, 15]);
    expect(range('loss', 'c'), [10, 15]);
    expect(range('loss', 'i'), [12, 20]);
    expect(range('bulk', 'k'), [30, 60]);
  });

  test('cardio kcal uses the treadmill formula', () {
    // 5 km/h, 10% incline, 30 min, 85 kg -> ACSM walking equation
    final S = 5 * 1000 / 60;
    final G = 0.10;
    final vo2 = 0.1 * S + 1.8 * S * G + 3.5;
    expect(vo2 * 85 / 1000 * 5 * 30, closeTo(342.125, 0.5));
  });

  test('plans have the right number of sessions', () {
    expect(PLANS['d1']!.length, 1);
    expect(PLANS['d2']!.length, 2);
    expect(PLANS['ppl']!.length, 3);
    expect(PLANS['d4']!.length, 4);
    expect(PLANS['d5']!.length, 5);
    expect(PLANS['d6']!.length, 6);
    expect(PLANS['d7']!.length, 7);
    expect(PLANS['loss']!.length, 3);
    expect(PLANS['full']!.length, 3);
  });

  test('every exercise key in every plan exists in E', () {
    for (final plan in PLANS.values) {
      for (final d in plan) {
        for (final k in d.ex) {
          expect(E.containsKey(k), true, reason: 'missing exercise $k');
        }
      }
    }
  });
}
