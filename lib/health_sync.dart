/// قراءة بيانات الصحة من Health Connect ورفعها لجدول health_samples.
///
/// التطبيق بيقرا بس، ومبيكتبش أي حاجة في Health Connect.
/// مفيش ضغط دم هنا خالص: لا قراءة ولا كتابة.
///
/// الجزء اللي بيكلم البلجن معزول ورا [HealthGateway] عشان التجميع ومسار
/// الصلاحيات يتختبروا من غير جهاز.
library;

import 'package:health/health.dart';

import 'api.dart';

/// صف واحد في health_samples.
class HealthSample {
  final String day; // yyyy-mm-dd
  final String metric;
  final double value;
  final String unit;
  final String source; // health_connect | manual
  const HealthSample(this.day, this.metric, this.value, this.unit,
      {this.source = 'health_connect'});

  Map<String, dynamic> toRow() => {
        'day': day,
        'metric': metric,
        'value': value,
        'unit': unit,
        'source': source,
      };

  @override
  String toString() => '$day $metric=$value $unit ($source)';
}

/// نقطة خام من أي مصدر. التجميع بيشتغل على النوع ده عشان يتختبر من غير جهاز.
class RawPoint {
  final String type; // steps | heart_rate | resting_hr | sleep | weight | active_calories
  final DateTime from;
  final DateTime to;
  final double value;
  final String unit; // kg | g | lb | steps | kcal | bpm | min
  final String source; // health_connect | manual

  const RawPoint(this.type, this.from, this.to, this.value,
      {this.unit = 'kg', this.source = 'health_connect'});
}

/// بوابة القراءة من Health Connect. في التطبيق بتتنفذ بالبلجن، وفي الاختبار بfake.
abstract class HealthGateway {
  Future<bool> available();
  Future<bool> granted();
  Future<bool> ask();
  Future<List<RawPoint>> read({required DateTime start, required DateTime end});
}

class _PluginGateway implements HealthGateway {
  final Health _h = Health();
  bool _ready = false;

  Future<void> _ensure() async {
    if (_ready) return;
    await _h.configure();
    _ready = true;
  }

  static const List<HealthDataType> _types = [
    HealthDataType.STEPS,
    HealthDataType.HEART_RATE,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.WEIGHT,
    HealthDataType.ACTIVE_ENERGY_BURNED,
  ];

  static String? typeKey(HealthDataType t) => switch (t) {
        HealthDataType.STEPS => 'steps',
        HealthDataType.HEART_RATE => 'heart_rate',
        HealthDataType.RESTING_HEART_RATE => 'resting_hr',
        HealthDataType.SLEEP_ASLEEP => 'sleep',
        HealthDataType.WEIGHT => 'weight',
        HealthDataType.ACTIVE_ENERGY_BURNED => 'active_calories',
        _ => null,
      };

  @override
  Future<bool> available() async {
    try {
      await _ensure();
      return await _h.isHealthConnectAvailable();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> granted() async {
    try {
      await _ensure();
      return (await _h.hasPermissions(_types)) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> ask() async {
    try {
      await _ensure();
      return await _h.requestAuthorization(_types);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<RawPoint>> read({required DateTime start, required DateTime end}) async {
    await _ensure();
    final pts = await _h.getHealthDataFromTypes(types: _types, startTime: start, endTime: end);
    final out = <RawPoint>[];
    for (final p in pts) {
      final key = typeKey(p.type);
      final v = p.value;
      if (key == null || v is! NumericHealthValue) continue;
      out.add(RawPoint(key, p.dateFrom, p.dateTo, v.numericValue.toDouble(),
          unit: p.unit.name.toLowerCase()));
    }
    return out;
  }
}

class HealthSync {
  /// القيم المسموح بيها في عمود metric.
  static const List<String> metrics = [
    'steps',
    'heart_rate_avg',
    'resting_hr',
    'sleep_minutes',
    'weight_kg',
    'active_calories',
  ];

  /// مفتاح الـupsert في health_samples.
  static const String conflictKey = 'user_id,day,metric,source';

  /// البوابة والرفع قابلين للاستبدال في الاختبار.
  static HealthGateway gateway = _PluginGateway();
  static Future<void> Function(Map<String, dynamic> row) upload =
      (row) => Api.upsert('health_samples', row, conflictKey);

  static String dayOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// أول يوم في النافذة (بما فيه اليوم الحالي): [days] يوم لورا من نص الليل.
  static DateTime windowStart(DateTime end, int days) {
    final n = days < 1 ? 1 : days;
    return DateTime(end.year, end.month, end.day - (n - 1));
  }

  /// تحويل الوزن للكيلو. أي وحدة مش معروفة بتتسيب زي ما هي.
  static double kgFrom(double v, String unit) {
    switch (unit.toLowerCase()) {
      case 'kg':
      case 'kilogram':
        return v;
      case 'g':
      case 'gram':
        return v / 1000;
      case 'lb':
      case 'pound':
        return v * 0.45359237;
      default:
        return v;
    }
  }

  static double _round1(double v) => double.parse(v.toStringAsFixed(1));

  /// بيحوّل النقط الخام لصف واحد لكل (يوم، مقياس).
  /// - خطوات/سعرات/نوم: مجموع اليوم (النوم بيتحسب على يوم ما صحيت).
  /// - نبض/نبض الراحة: متوسط اليوم.
  /// - الوزن: آخر قراءة في اليوم (لو نفس اللحظة من مصدرين، اليدوي بيكسب).
  static List<HealthSample> aggregate(List<RawPoint> pts) {
    final sums = <String, double>{};
    final counts = <String, int>{};
    final latestAt = <String, DateTime>{};
    final latestVal = <String, double>{};
    final latestSrc = <String, String>{};
    final firstSrc = <String, String>{};

    void addSum(String key, double v, String src) {
      sums[key] = (sums[key] ?? 0) + v;
      firstSrc.putIfAbsent(key, () => src);
    }

    void addAvg(String key, double v, String src) {
      sums[key] = (sums[key] ?? 0) + v;
      counts[key] = (counts[key] ?? 0) + 1;
      firstSrc.putIfAbsent(key, () => src);
    }

    for (final p in pts) {
      switch (p.type) {
        case 'steps':
          addSum('${dayOf(p.from)}|steps|steps', p.value, p.source);
        case 'active_calories':
          addSum('${dayOf(p.from)}|active_calories|kcal', p.value, p.source);
        case 'sleep':
          addSum('${dayOf(p.to)}|sleep_minutes|min', p.to.difference(p.from).inMinutes.toDouble(), p.source);
        case 'heart_rate':
          addAvg('${dayOf(p.from)}|heart_rate_avg|bpm', p.value, p.source);
        case 'resting_hr':
          addAvg('${dayOf(p.from)}|resting_hr|bpm', p.value, p.source);
        case 'weight':
          final key = '${dayOf(p.from)}|weight_kg|kg';
          final kg = kgFrom(p.value, p.unit);
          final prev = latestAt[key];
          final wins = prev == null ||
              p.from.isAfter(prev) ||
              (p.from.isAtSameMomentAs(prev) && p.source == 'manual' && latestSrc[key] != 'manual');
          if (wins) {
            latestAt[key] = p.from;
            latestVal[key] = kg;
            latestSrc[key] = p.source;
          }
      }
    }

    final out = <HealthSample>[];
    sums.forEach((key, total) {
      final parts = key.split('|');
      final isAvg = parts[1] == 'heart_rate_avg' || parts[1] == 'resting_hr';
      final v = isAvg ? total / (counts[key] ?? 1) : total;
      out.add(HealthSample(parts[0], parts[1], _round1(v), parts[2],
          source: firstSrc[key] ?? 'health_connect'));
    });
    latestVal.forEach((key, v) {
      final parts = key.split('|');
      out.add(HealthSample(parts[0], parts[1], _round1(v), parts[2],
          source: latestSrc[key] ?? 'health_connect'));
    });
    out.sort((a, b) => a.day == b.day ? a.metric.compareTo(b.metric) : b.day.compareTo(a.day));
    return out;
  }

  static Future<bool> available() => gateway.available();

  static Future<bool> granted() => gateway.granted();

  static Future<bool> ask() => gateway.ask();

  /// بيقرا آخر [days] يوم ويحوّلهم لصفوف جاهزة للرفع.
  static Future<List<HealthSample>> fetch({int days = 7, DateTime? now}) async {
    final end = now ?? DateTime.now();
    final start = windowStart(end, days);
    final pts = await gateway.read(start: start, end: end);
    return aggregate(pts);
  }

  /// بيقرا ويرفع. بيرجّع عدد الصفوف المرفوعة، أو -1 لو مفيش صلاحية.
  static Future<int> sync({int days = 7, DateTime? now}) async {
    if (!await gateway.granted()) return -1;
    final rows = await fetch(days: days, now: now);
    for (final r in rows) {
      await upload(r.toRow());
    }
    return rows.length;
  }
}
