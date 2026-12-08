import 'package:flutter_test/flutter_test.dart';

import 'package:elhadid/health_sync.dart';

class FakeGateway implements HealthGateway {
  final bool avail;
  final bool grant;
  final bool askOk;
  final List<RawPoint> points;
  final bool throwRead;
  DateTime? lastStart;
  DateTime? lastEnd;
  int reads = 0;

  FakeGateway({
    this.avail = true,
    this.grant = true,
    this.askOk = true,
    this.points = const [],
    this.throwRead = false,
  });

  @override
  Future<bool> available() async => avail;
  @override
  Future<bool> granted() async => grant;
  @override
  Future<bool> ask() async => askOk;
  @override
  Future<List<RawPoint>> read({required DateTime start, required DateTime end}) async {
    reads++;
    lastStart = start;
    lastEnd = end;
    if (throwRead) throw StateError('read failed');
    return points;
  }
}

RawPoint p(String type, DateTime from, DateTime to, double v,
        {String unit = 'kg', String source = 'health_connect'}) =>
    RawPoint(type, from, to, v, unit: unit, source: source);

HealthSample one(List<HealthSample> rows, String day, String metric) =>
    rows.firstWhere((r) => r.day == day && r.metric == metric);

bool has(List<HealthSample> rows, String day, String metric) =>
    rows.any((r) => r.day == day && r.metric == metric);

void main() {
  group('تجميع الأيام', () {
    test('خطوات نفس اليوم بتتجمع', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 3000, unit: 'steps'),
        p('steps', DateTime(2026, 12, 7, 15), DateTime(2026, 12, 7, 16), 2123, unit: 'steps'),
      ]);
      expect(one(r, '2026-12-07', 'steps').value, 5123);
      expect(r.length, 1);
    });

    test('خطوات يومين = صفين', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 6, 9), DateTime(2026, 12, 6, 10), 100, unit: 'steps'),
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 200, unit: 'steps'),
      ]);
      expect(r.length, 2);
      expect(one(r, '2026-12-06', 'steps').value, 100);
      expect(one(r, '2026-12-07', 'steps').value, 200);
    });

    test('اليوم بيتكتب بصيغة yyyy-mm-dd بأصفار', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 1, 5, 9), DateTime(2026, 1, 5, 10), 10, unit: 'steps'),
      ]);
      expect(r.first.day, '2026-01-05');
      expect(r.first.day.length, 10);
    });

    test('آخر يوم في السنة', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 31, 23), DateTime(2026, 12, 31, 23, 30), 50, unit: 'steps'),
      ]);
      expect(r.first.day, '2026-12-31');
    });

    test('أول يوم في السنة', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2027, 1, 1, 0), DateTime(2027, 1, 1, 1), 7, unit: 'steps'),
      ]);
      expect(r.first.day, '2027-01-01');
    });

    test('نقطة نص الليل بتتحسب على اليوم الجديد', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 0), DateTime(2026, 12, 7, 0, 30), 11, unit: 'steps'),
      ]);
      expect(r.first.day, '2026-12-07');
    });

    test('الترتيب: الأحدث يوم أولاً', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 6, 9), DateTime(2026, 12, 6, 10), 1, unit: 'steps'),
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 2, unit: 'steps'),
      ]);
      expect(r.first.day, '2026-12-07');
      expect(r.last.day, '2026-12-06');
    });
  });

  group('النوم على يوم الصحوة', () {
    test('نوم من ٢٣ لـ٧ بيتحسب على يوم الصحوة', () {
      final r = HealthSync.aggregate([
        p('sleep', DateTime(2026, 12, 7, 23), DateTime(2026, 12, 8, 7), 0),
      ]);
      expect(has(r, '2026-12-08', 'sleep_minutes'), isTrue);
      expect(has(r, '2026-12-07', 'sleep_minutes'), isFalse);
      expect(one(r, '2026-12-08', 'sleep_minutes').value, 480);
    });

    test('قيلولة في نفس اليوم بتتحسب نفس اليوم', () {
      final r = HealthSync.aggregate([
        p('sleep', DateTime(2026, 12, 7, 14), DateTime(2026, 12, 7, 15), 0),
      ]);
      expect(one(r, '2026-12-07', 'sleep_minutes').value, 60);
    });

    test('نومتين في نفس يوم الصحوة بيتجمعوا', () {
      final r = HealthSync.aggregate([
        p('sleep', DateTime(2026, 12, 7, 23), DateTime(2026, 12, 8, 3), 0),
        p('sleep', DateTime(2026, 12, 8, 4), DateTime(2026, 12, 8, 8), 0),
      ]);
      expect(one(r, '2026-12-08', 'sleep_minutes').value, 480);
    });

    test('الدقايق من الفرق بين الوقتين', () {
      final r = HealthSync.aggregate([
        p('sleep', DateTime(2026, 12, 7, 1), DateTime(2026, 12, 7, 2, 30), 0),
      ]);
      expect(one(r, '2026-12-07', 'sleep_minutes').value, 90);
    });

    test('نوم بصفر مدة بيطلع صفر مش بيتشال', () {
      final r = HealthSync.aggregate([
        p('sleep', DateTime(2026, 12, 7, 1), DateTime(2026, 12, 7, 1), 0),
      ]);
      expect(one(r, '2026-12-07', 'sleep_minutes').value, 0);
    });
  });

  group('الوزن: آخر قراءة', () {
    test('آخر قراءة في اليوم بتكسب', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 99.9),
        p('weight', DateTime(2026, 12, 7, 20), DateTime(2026, 12, 7, 20), 99.4),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, 99.4);
    });

    test('الترتيب في الدخل مش مهم', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 20), DateTime(2026, 12, 7, 20), 98.2),
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 99.9),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, 98.2);
    });

    test('قراءة واحدة', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 95),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, 95);
    });

    test('يومين = صفين وزن', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 6, 7), DateTime(2026, 12, 6, 7), 96),
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 95),
      ]);
      expect(r.where((x) => x.metric == 'weight_kg').length, 2);
    });

    test('نفس اللحظة من مصدرين: اليدوي بيكسب', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 99, source: 'health_connect'),
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 97, source: 'manual'),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, 97);
      expect(one(r, '2026-12-07', 'weight_kg').source, 'manual');
    });
  });

  group('المتوسطات', () {
    test('متوسط النبض', () {
      final r = HealthSync.aggregate([
        p('heart_rate', DateTime(2026, 12, 7, 10), DateTime(2026, 12, 7, 10), 80, unit: 'bpm'),
        p('heart_rate', DateTime(2026, 12, 7, 11), DateTime(2026, 12, 7, 11), 100, unit: 'bpm'),
      ]);
      expect(one(r, '2026-12-07', 'heart_rate_avg').value, 90);
    });

    test('متوسط نبض الراحة', () {
      final r = HealthSync.aggregate([
        p('resting_hr', DateTime(2026, 12, 7, 6), DateTime(2026, 12, 7, 6), 60, unit: 'bpm'),
        p('resting_hr', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 64, unit: 'bpm'),
      ]);
      expect(one(r, '2026-12-07', 'resting_hr').value, 62);
    });

    test('المتوسط بيتقرب لرقم عشري واحد', () {
      final r = HealthSync.aggregate([
        p('heart_rate', DateTime(2026, 12, 7, 10), DateTime(2026, 12, 7, 10), 70, unit: 'bpm'),
        p('heart_rate', DateTime(2026, 12, 7, 11), DateTime(2026, 12, 7, 11), 71, unit: 'bpm'),
        p('heart_rate', DateTime(2026, 12, 7, 12), DateTime(2026, 12, 7, 12), 72, unit: 'bpm'),
      ]);
      expect(one(r, '2026-12-07', 'heart_rate_avg').value, 71);
    });

    test('قراءة واحدة: المتوسط = القيمة', () {
      final r = HealthSync.aggregate([
        p('heart_rate', DateTime(2026, 12, 7, 10), DateTime(2026, 12, 7, 10), 77, unit: 'bpm'),
      ]);
      expect(one(r, '2026-12-07', 'heart_rate_avg').value, 77);
    });

    test('المتوسط بيتحسب لكل يوم لوحده', () {
      final r = HealthSync.aggregate([
        p('heart_rate', DateTime(2026, 12, 6, 10), DateTime(2026, 12, 6, 10), 60, unit: 'bpm'),
        p('heart_rate', DateTime(2026, 12, 7, 10), DateTime(2026, 12, 7, 10), 90, unit: 'bpm'),
      ]);
      expect(one(r, '2026-12-06', 'heart_rate_avg').value, 60);
      expect(one(r, '2026-12-07', 'heart_rate_avg').value, 90);
    });
  });

  group('المجاميع', () {
    test('سعرات النشاط بتتجمع', () {
      final r = HealthSync.aggregate([
        p('active_calories', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 320, unit: 'kcal'),
        p('active_calories', DateTime(2026, 12, 7, 18), DateTime(2026, 12, 7, 19), 180, unit: 'kcal'),
      ]);
      expect(one(r, '2026-12-07', 'active_calories').value, 500);
    });

    test('الخطوات والسعرات مستقلين', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 1000, unit: 'steps'),
        p('active_calories', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 40, unit: 'kcal'),
      ]);
      expect(one(r, '2026-12-07', 'steps').value, 1000);
      expect(one(r, '2026-12-07', 'active_calories').value, 40);
    });

    test('قيم بكسر بتتقرب لرقم عشري واحد', () {
      final r = HealthSync.aggregate([
        p('active_calories', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 12.36, unit: 'kcal'),
        p('active_calories', DateTime(2026, 12, 7, 10), DateTime(2026, 12, 7, 11), 0.11, unit: 'kcal'),
      ]);
      // 12.36 + 0.11 = 12.47 => 12.5
      expect(one(r, '2026-12-07', 'active_calories').value, 12.5);
    });

    test('صفر بيتسجل كصفر', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 0, unit: 'steps'),
      ]);
      expect(one(r, '2026-12-07', 'steps').value, 0);
    });
  });

  group('مقاييس ناقصة وبيانات فاضية', () {
    test('مفيش نقاط: مفيش صفوف', () {
      expect(HealthSync.aggregate(const []), isEmpty);
    });

    test('خطوات بس: صف واحد', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 10, unit: 'steps'),
      ]);
      expect(r.length, 1);
    });

    test('نوع مش معروف بيتجاهل', () {
      final r = HealthSync.aggregate([
        p('blood_pressure', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 120),
      ]);
      expect(r, isEmpty);
    });

    test('نوم بس: صف واحد', () {
      final r = HealthSync.aggregate([
        p('sleep', DateTime(2026, 12, 7, 23), DateTime(2026, 12, 8, 7), 0),
      ]);
      expect(r.length, 1);
      expect(r.first.metric, 'sleep_minutes');
    });

    test('مفيش وزن: مفيش صف وزن', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 10, unit: 'steps'),
      ]);
      expect(r.any((x) => x.metric == 'weight_kg'), isFalse);
    });

    test('كل المقاييس مع بعض: ٦ صفوف في اليوم', () {
      final d = DateTime(2026, 12, 7);
      final r = HealthSync.aggregate([
        p('steps', d.add(const Duration(hours: 9)), d.add(const Duration(hours: 10)), 100, unit: 'steps'),
        p('heart_rate', d.add(const Duration(hours: 9)), d.add(const Duration(hours: 9)), 70, unit: 'bpm'),
        p('resting_hr', d.add(const Duration(hours: 6)), d.add(const Duration(hours: 6)), 55, unit: 'bpm'),
        p('sleep', d.add(const Duration(hours: -1)), d.add(const Duration(hours: 6)), 0),
        p('weight', d.add(const Duration(hours: 7)), d.add(const Duration(hours: 7)), 99),
        p('active_calories', d.add(const Duration(hours: 9)), d.add(const Duration(hours: 10)), 200, unit: 'kcal'),
      ]);
      expect(r.length, 6);
      expect(r.map((x) => x.metric).toSet(), HealthSync.metrics.toSet());
    });
  });

  group('التكرار ومفتاح الـupsert', () {
    test('مفتاح الـupsert بالشكل المتفق عليه', () {
      expect(HealthSync.conflictKey, 'user_id,day,metric,source');
    });

    test('الصف فيه الحقول الخمسة', () {
      final row = const HealthSample('2026-12-07', 'steps', 100, 'steps').toRow();
      expect(row.keys.toSet(), {'day', 'metric', 'value', 'unit', 'source'});
    });

    test('المصدر الافتراضي health_connect', () {
      expect(const HealthSample('2026-12-07', 'steps', 1, 'steps').toRow()['source'], 'health_connect');
    });

    test('نقطتين متطابقتين في نفس اللحظة بيتجمعوا (سلوك معلن)', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 9), 100, unit: 'steps'),
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 9), 100, unit: 'steps'),
      ]);
      expect(r.length, 1);
      expect(one(r, '2026-12-07', 'steps').value, 200);
    });

    test('الوزن: صف واحد بس في اليوم مهما زادت القراءات', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 99),
        p('weight', DateTime(2026, 12, 7, 12), DateTime(2026, 12, 7, 12), 98.5),
        p('weight', DateTime(2026, 12, 7, 20), DateTime(2026, 12, 7, 20), 98),
      ]);
      expect(r.where((x) => x.metric == 'weight_kg').length, 1);
    });

    test('أسماء المقاييس كلها من القايمة المسموحة', () {
      final d = DateTime(2026, 12, 7);
      final r = HealthSync.aggregate([
        p('steps', d, d, 1, unit: 'steps'),
        p('heart_rate', d, d, 70, unit: 'bpm'),
        p('resting_hr', d, d, 55, unit: 'bpm'),
        p('sleep', d, d.add(const Duration(hours: 7)), 0),
        p('weight', d, d, 99),
        p('active_calories', d, d, 10, unit: 'kcal'),
      ]);
      for (final row in r) {
        expect(HealthSync.metrics.contains(row.metric), isTrue, reason: row.metric);
      }
    });
  });

  group('نافذة الأيام', () {
    test('٧ أيام = ٦ أيام لورا من نص الليل', () {
      expect(HealthSync.windowStart(DateTime(2026, 12, 8, 15, 30), 7), DateTime(2026, 12, 2));
    });

    test('يوم واحد = نص ليل النهاردة', () {
      expect(HealthSync.windowStart(DateTime(2026, 12, 8, 15, 30), 1), DateTime(2026, 12, 8));
    });

    test('البداية دايمًا نص الليل', () {
      final s = HealthSync.windowStart(DateTime(2026, 12, 8, 23, 59), 3);
      expect(s.hour, 0);
      expect(s.minute, 0);
    });

    test('عبر حدود الشهر', () {
      expect(HealthSync.windowStart(DateTime(2026, 3, 2, 10), 7), DateTime(2026, 2, 24));
    });

    test('عبر حدود السنة', () {
      expect(HealthSync.windowStart(DateTime(2027, 1, 3, 10), 7), DateTime(2026, 12, 28));
    });

    test('٣٠ يوم', () {
      expect(HealthSync.windowStart(DateTime(2026, 12, 8, 10), 30), DateTime(2026, 11, 9));
    });

    test('صفر أو سالب بيتعامل كيوم واحد', () {
      expect(HealthSync.windowStart(DateTime(2026, 12, 8, 10), 0), DateTime(2026, 12, 8));
      expect(HealthSync.windowStart(DateTime(2026, 12, 8, 10), -5), DateTime(2026, 12, 8));
    });
  });

  group('أولوية المصدر', () {
    test('وزن يدوي أحدث بيكسب', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 99),
        p('weight', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 9), 97, source: 'manual'),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, 97);
    });

    test('وزن Health Connect أحدث بيكسب', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 97, source: 'manual'),
        p('weight', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 9), 99),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, 99);
    });

    test('الخطوات من مصدرين بتتجمع', () {
      final r = HealthSync.aggregate([
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 100, unit: 'steps'),
        p('steps', DateTime(2026, 12, 7, 11), DateTime(2026, 12, 7, 12), 50, unit: 'steps', source: 'manual'),
      ]);
      expect(one(r, '2026-12-07', 'steps').value, 150);
    });

    test('مصدر صف الوزن بيتكتب صح', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 99, source: 'manual'),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').toRow()['source'], 'manual');
    });
  });

  group('تحويل الوحدات', () {
    test('كيلو زي ما هو', () => expect(HealthSync.kgFrom(99.9, 'kg'), 99.9));
    test('جرام لكيلو', () => expect(HealthSync.kgFrom(99900, 'g'), 99.9));
    test('رطل لكيلو', () => expect(HealthSync.kgFrom(220, 'lb'), closeTo(99.79, 0.01)));
    test('وحدة مش معروفة بتتسيب', () => expect(HealthSync.kgFrom(50, 'stone'), 50));
    test('حروف كبيرة بتتعامل صح', () => expect(HealthSync.kgFrom(1000, 'G'), 1));
    test('وزن بالجرام في التجميع بيتحول', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 99400, unit: 'g'),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, 99.4);
    });
    test('وزن بالرطل في التجميع بيتحول', () {
      final r = HealthSync.aggregate([
        p('weight', DateTime(2026, 12, 7, 7), DateTime(2026, 12, 7, 7), 220, unit: 'lb'),
      ]);
      expect(one(r, '2026-12-07', 'weight_kg').value, closeTo(99.8, 0.05));
    });
    test('الوحدات في الصفوف صح', () {
      final d = DateTime(2026, 12, 7);
      final r = HealthSync.aggregate([
        p('steps', d, d, 1, unit: 'steps'),
        p('sleep', d, d.add(const Duration(hours: 1)), 0),
        p('weight', d, d, 99),
        p('active_calories', d, d, 1, unit: 'kcal'),
        p('heart_rate', d, d, 70, unit: 'bpm'),
      ]);
      expect(one(r, '2026-12-07', 'steps').unit, 'steps');
      expect(one(r, '2026-12-07', 'sleep_minutes').unit, 'min');
      expect(one(r, '2026-12-07', 'weight_kg').unit, 'kg');
      expect(one(r, '2026-12-07', 'active_calories').unit, 'kcal');
      expect(one(r, '2026-12-07', 'heart_rate_avg').unit, 'bpm');
    });
  });

  group('البوابة والصلاحيات', () {
    late HealthGateway saved;
    late Future<void> Function(Map<String, dynamic>) savedUpload;
    setUp(() {
      saved = HealthSync.gateway;
      savedUpload = HealthSync.upload;
    });
    tearDown(() {
      HealthSync.gateway = saved;
      HealthSync.upload = savedUpload;
    });

    test('مفيش صلاحية: sync بيرجع -1 ومبيرفعش حاجة', () async {
      final up = <Map<String, dynamic>>[];
      HealthSync.gateway = FakeGateway(grant: false, points: [
        p('steps', DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 10), 10, unit: 'steps'),
      ]);
      HealthSync.upload = (row) async => up.add(row);
      final n = await HealthSync.sync(now: DateTime(2026, 12, 8, 10));
      expect(n, -1);
      expect(up, isEmpty);
    });

    test('صلاحية موجودة وبيانات فاضية: صفر رفع', () async {
      final up = <Map<String, dynamic>>[];
      HealthSync.gateway = FakeGateway(points: const []);
      HealthSync.upload = (row) async => up.add(row);
      expect(await HealthSync.sync(now: DateTime(2026, 12, 8, 10)), 0);
      expect(up, isEmpty);
    });

    test('كل صف بيترفع مرة واحدة', () async {
      final up = <Map<String, dynamic>>[];
      final d = DateTime(2026, 12, 7);
      HealthSync.gateway = FakeGateway(points: [
        p('steps', d, d, 100, unit: 'steps'),
        p('weight', d, d, 99),
      ]);
      HealthSync.upload = (row) async => up.add(row);
      final n = await HealthSync.sync(now: DateTime(2026, 12, 8, 10));
      expect(n, 2);
      expect(up.length, 2);
      expect(up.map((r) => r['metric']).toSet(), {'steps', 'weight_kg'});
    });

    test('النافذة المبعوتة للبوابة صح', () async {
      final g = FakeGateway(points: const []);
      HealthSync.gateway = g;
      HealthSync.upload = (row) async {};
      await HealthSync.fetch(days: 7, now: DateTime(2026, 12, 8, 15, 30));
      expect(g.lastStart, DateTime(2026, 12, 2));
      expect(g.lastEnd, DateTime(2026, 12, 8, 15, 30));
    });

    test('نافذة يوم واحد', () async {
      final g = FakeGateway(points: const []);
      HealthSync.gateway = g;
      await HealthSync.fetch(days: 1, now: DateTime(2026, 12, 8, 15));
      expect(g.lastStart, DateTime(2026, 12, 8));
    });

    test('قراءة البوابة بتفشل: الخطأ بيطلع', () async {
      HealthSync.gateway = FakeGateway(throwRead: true);
      await expectLater(HealthSync.fetch(now: DateTime(2026, 12, 8)), throwsA(isA<StateError>()));
    });

    test('available/granted/ask بيمروا على البوابة', () async {
      HealthSync.gateway = FakeGateway(avail: false, grant: false, askOk: false);
      expect(await HealthSync.available(), isFalse);
      expect(await HealthSync.granted(), isFalse);
      expect(await HealthSync.ask(), isFalse);
    });

    test('الرفع بيفشل: الخطأ بيطلع ومش بيكمل', () async {
      final d = DateTime(2026, 12, 7);
      HealthSync.gateway = FakeGateway(points: [
        p('steps', d, d, 1, unit: 'steps'),
        p('weight', d, d, 99),
      ]);
      var calls = 0;
      HealthSync.upload = (row) async {
        calls++;
        throw StateError('upload failed');
      };
      await expectLater(HealthSync.sync(now: DateTime(2026, 12, 8)), throwsA(isA<StateError>()));
      expect(calls, 1);
    });
  });
}
