import 'package:flutter_test/flutter_test.dart';

import 'package:elhadid/health_summary.dart';

Map<String, dynamic> row(String day, String metric, num v) => {'day': day, 'metric': metric, 'value': v};

void main() {
  test('مفيش صفوف: الملخص فاضي والبرومبت فاضي', () {
    final s = HealthSummary.fromRows(const []);
    expect(s.isEmpty, isTrue);
    expect(s.promptBlock, '');
    expect(s.headline.contains('مفيش بيانات'), isTrue);
  });

  test('بيجمع المقاييس على اليوم الواحد', () {
    final s = HealthSummary.fromRows([
      row('2026-12-07', 'steps', 8000),
      row('2026-12-07', 'sleep_minutes', 420),
      row('2026-12-07', 'weight_kg', 99.4),
    ]);
    expect(s.daysWithData, 1);
    expect(s.days.first.steps, 8000);
    expect(s.days.first.sleepHours, 7);
  });

  test('المتوسطات', () {
    final s = HealthSummary.fromRows([
      row('2026-12-07', 'steps', 8000),
      row('2026-12-06', 'steps', 4000),
    ]);
    expect(s.stepsAvg, 6000);
  });

  test('تغيّر الوزن من أول لأخر يوم', () {
    final s = HealthSummary.fromRows([
      row('2026-12-07', 'weight_kg', 98),
      row('2026-12-01', 'weight_kg', 99.5),
    ]);
    expect(s.weightFirst, 99.5);
    expect(s.weightLast, 98);
    expect(s.weightDelta, -1.5);
  });

  test('الترتيب: الأحدث أولاً', () {
    final s = HealthSummary.fromRows([
      row('2026-12-01', 'steps', 1),
      row('2026-12-07', 'steps', 2),
    ]);
    expect(s.days.first.day, '2026-12-07');
  });

  test('صفوف بايظة بتتجاهل', () {
    final s = HealthSummary.fromRows([
      {'day': '', 'metric': 'steps', 'value': 5},
      {'day': '2026-12-07', 'metric': '', 'value': 5},
      {'day': '2026-12-07', 'metric': 'steps', 'value': 'abc'},
      row('2026-12-07', 'steps', 10),
    ]);
    expect(s.daysWithData, 1);
    expect(s.days.first.steps, 10);
  });

  test('قيمة نصية رقمية بتتقري', () {
    final s = HealthSummary.fromRows([
      {'day': '2026-12-07', 'metric': 'steps', 'value': '1200'},
    ]);
    expect(s.days.first.steps, 1200);
  });

  test('تحذير النوم القليل', () {
    final s = HealthSummary.fromRows([row('2026-12-07', 'sleep_minutes', 300)]);
    expect(s.flags.any((f) => f.contains('نومك')), isTrue);
  });

  test('تحذير الخطوات القليلة', () {
    final s = HealthSummary.fromRows([row('2026-12-07', 'steps', 1500)]);
    expect(s.flags.any((f) => f.contains('خطواتك')), isTrue);
  });

  test('تحذير تغيّر الوزن', () {
    final s = HealthSummary.fromRows([
      row('2026-12-07', 'weight_kg', 101),
      row('2026-12-01', 'weight_kg', 99.5),
    ]);
    expect(s.flags.any((f) => f.contains('زاد')), isTrue);
  });

  test('برومبت المدرب فيه الأرقام والتعليمات', () {
    final s = HealthSummary.fromRows([
      row('2026-12-07', 'steps', 8000),
      row('2026-12-07', 'sleep_minutes', 300),
      row('2026-12-07', 'resting_hr', 62),
    ]);
    final b = s.promptBlock;
    expect(b.contains('8000'), isTrue);
    expect(b.contains('5.0 ساعة'), isTrue);
    expect(b.contains('62'), isTrue);
    expect(b.contains('تعدّل خطة اليوم'), isTrue);
  });

  test('العنوان فيه ملخص قصير', () {
    final s = HealthSummary.fromRows([
      row('2026-12-07', 'steps', 8000),
      row('2026-12-07', 'sleep_minutes', 420),
    ]);
    expect(s.headline.contains('خطوات'), isTrue);
    expect(s.headline.contains('نوم'), isTrue);
  });

  test('يوم واحد من غير وزن: مفيش تغيّر وزن', () {
    final s = HealthSummary.fromRows([row('2026-12-07', 'steps', 100)]);
    expect(s.weightDelta, isNull);
    expect(s.weightFirst, isNull);
  });

  test('برومبت من غير تحذيرات لما الأرقام كويسة', () {
    final s = HealthSummary.fromRows([
      row('2026-12-07', 'steps', 9000),
      row('2026-12-07', 'sleep_minutes', 480),
    ]);
    expect(s.flags, isEmpty);
    expect(s.promptBlock.contains('9000'), isTrue);
    expect(s.promptBlock.contains('8.0 ساعة'), isTrue);
  });

  test('وزن بس: العنوان بيقول الوزن ومفيش خطوات', () {
    final s = HealthSummary.fromRows([row('2026-12-07', 'weight_kg', 97.5)]);
    expect(s.headline.contains('الوزن'), isTrue);
    expect(s.headline.contains('خطوات'), isFalse);
  });

  test('الموافقة مفتوحة: بلوك الساعة بيتضاف للبرومبت', () {
    final h = HealthSummary.fromRows([row('2026-12-07', 'steps', 9000)]);
    final out = promptWithHealth('سياق', h, sendToCoach: true);
    expect(out.startsWith('سياق\n\n'), isTrue);
    expect(out.contains('9000'), isTrue);
  });

  test('الموافقة مقفولة: مفيش أي أرقام ساعة في البرومبت', () {
    final h = HealthSummary.fromRows([
      row('2026-12-07', 'steps', 9000),
      row('2026-12-07', 'weight_kg', 97.5),
    ]);
    final out = promptWithHealth('سياق', h, sendToCoach: false);
    expect(out, 'سياق');
    expect(out.contains('9000'), isFalse);
    expect(out.contains('97.5'), isFalse);
  });

  test('مفيش داتا: البرومبت بيفضل زي ما هو حتى لو الموافقة مفتوحة', () {
    const empty = HealthSummary([]);
    expect(promptWithHealth('سياق', empty, sendToCoach: true), 'سياق');
  });

  test('الافتراضي إن الإرسال مقفول والمفتاح ثابت', () {
    expect(kHealthSendDefault, isFalse);
    expect(kHealthConsentKey, 'health_send_to_coach');
  });

  test('الافتراضي المقفول معناه: مستخدم جديد مش بيتبعت له أي حاجة', () {
    final h = HealthSummary.fromRows([row('2026-12-07', 'steps', 9000)]);
    // نفس القيمة اللي Store بيبدأ بيها قبل ما المستخدم يختار.
    final out = promptWithHealth('سياق', h, sendToCoach: kHealthSendDefault);
    expect(out, 'سياق');
    expect(out.contains('9000'), isFalse);
  });
}
