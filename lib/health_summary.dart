/// ملخص أسبوعي من صفوف health_samples + بلوك نصي بيتحط في برومبت المدرب.
library;

/// مفتاح تخزين موافقة إرسال الملخص للمدرب.
const String kHealthConsentKey = 'health_send_to_coach';

/// الافتراضي: مقفول — مفيش مشاركة لداتا الساعة مع المدرب غير بموافقة صريحة من المستخدم.
const bool kHealthSendDefault = false;

/// البرومبت النهائي: البلوك بيتحط بس لو الموافقة مفتوحة وفيه داتا.
String promptWithHealth(String ctx, HealthSummary h, {required bool sendToCoach}) {
  if (!sendToCoach) return ctx;
  final b = h.promptBlock;
  return b.isEmpty ? ctx : '$ctx\n\n$b';
}

class HealthDay {
  final String day;
  final double? steps;
  final double? sleepMin;
  final double? weightKg;
  final double? restingHr;
  final double? hrAvg;
  final double? kcal;
  const HealthDay(this.day,
      {this.steps, this.sleepMin, this.weightKg, this.restingHr, this.hrAvg, this.kcal});

  bool get hasData =>
      steps != null || sleepMin != null || weightKg != null || restingHr != null || hrAvg != null || kcal != null;

  double? get sleepHours => sleepMin == null ? null : sleepMin! / 60;
}

class HealthSummary {
  final List<HealthDay> days; // الأحدث أولاً
  const HealthSummary(this.days);

  /// من صفوف الجدول: [{day, metric, value}, ...]
  static HealthSummary fromRows(List<Map<String, dynamic>> rows) {
    final byDay = <String, Map<String, double>>{};
    for (final r in rows) {
      final day = (r['day'] ?? '').toString();
      final metric = (r['metric'] ?? '').toString();
      final v = r['value'];
      final n = v is num ? v.toDouble() : double.tryParse('$v');
      if (day.isEmpty || metric.isEmpty || n == null) continue;
      byDay.putIfAbsent(day, () => {})[metric] = n;
    }
    final days = byDay.entries.map((e) {
      final m = e.value;
      return HealthDay(e.key,
          steps: m['steps'],
          sleepMin: m['sleep_minutes'],
          weightKg: m['weight_kg'],
          restingHr: m['resting_hr'],
          hrAvg: m['heart_rate_avg'],
          kcal: m['active_calories']);
    }).toList()
      ..sort((a, b) => b.day.compareTo(a.day));
    return HealthSummary(days);
  }

  bool get isEmpty => days.where((d) => d.hasData).isEmpty;
  int get daysWithData => days.where((d) => d.hasData).length;

  double? get stepsAvg => _avg(days.map((d) => d.steps));
  double? get sleepHoursAvg => _avg(days.map((d) => d.sleepHours));
  double? get restingHrAvg => _avg(days.map((d) => d.restingHr));
  double? get kcalAvg => _avg(days.map((d) => d.kcal));

  /// أول وزن وآخر وزن في المدى (الأيام مرتبة الأحدث أولاً).
  double? get weightFirst {
    for (final d in days.reversed) {
      if (d.weightKg != null) return d.weightKg;
    }
    return null;
  }

  double? get weightLast {
    for (final d in days) {
      if (d.weightKg != null) return d.weightKg;
    }
    return null;
  }

  double? get weightDelta {
    final a = weightFirst, b = weightLast;
    if (a == null || b == null) return null;
    return double.parse((b - a).toStringAsFixed(1));
  }

  static double? _avg(Iterable<double?> xs) {
    final v = xs.whereType<double>().toList();
    if (v.isEmpty) return null;
    return double.parse((v.reduce((a, b) => a + b) / v.length).toStringAsFixed(1));
  }

  /// جمل تحذير بتتقال للمستخدم وللمدرب.
  List<String> get flags {
    final out = <String>[];
    final s = sleepHoursAvg;
    if (s != null && s < 6) out.add('نومك متوسط ${s.toStringAsFixed(1)} ساعة في الليلة، وده أقل من ٦.');
    final st = stepsAvg;
    if (st != null && st < 4000) out.add('خطواتك متوسط ${st.round()} في اليوم، وده قليل.');
    final d = weightDelta;
    if (d != null && d.abs() >= 1.0) {
      out.add(d > 0 ? 'وزنك زاد ${d.abs()} كجم في الفترة دي.' : 'وزنك نزل ${d.abs()} كجم في الفترة دي.');
    }
    return out;
  }

  /// سطر واحد يظهر في شاشة الملخص.
  String get headline {
    if (isEmpty) return 'لسه مفيش بيانات من الساعة. اربط Health Connect من «حسابي».';
    final parts = <String>[];
    final st = stepsAvg;
    if (st != null) parts.add('خطوات ${st.round()}');
    final s = sleepHoursAvg;
    if (s != null) parts.add('نوم ${s.toStringAsFixed(1)} س');
    final w = weightDelta;
    if (w != null) parts.add(w == 0 ? 'الوزن ثابت' : 'الوزن ${w > 0 ? '+' : ''}$w كجم');
    return parts.join(' · ');
  }

  /// البلوك اللي بيتحط في برومبت المدرب. فاضي لو مفيش بيانات.
  String get promptBlock {
    if (isEmpty) return '';
    final b = StringBuffer('بيانات الساعة آخر $daysWithData يوم (Health Connect):\n');
    final st = stepsAvg;
    if (st != null) b.writeln('- متوسط الخطوات: ${st.round()} في اليوم');
    final s = sleepHoursAvg;
    if (s != null) b.writeln('- متوسط النوم: ${s.toStringAsFixed(1)} ساعة');
    final r = restingHrAvg;
    if (r != null) b.writeln('- متوسط نبض الراحة: ${r.round()}');
    final k = kcalAvg;
    if (k != null) b.writeln('- متوسط سعرات النشاط: ${k.round()}');
    final w = weightDelta;
    if (w != null) b.writeln('- تغيّر الوزن في الفترة: ${w > 0 ? '+' : ''}$w كجم');
    for (final f in flags) {
      b.writeln('- $f');
    }
    b.writeln('استخدم الأرقام دي عشان تعدّل خطة اليوم (سعرات/كارديو/راحة) لو لازم، واذكر السبب في جملة قصيرة.');
    return b.toString();
  }
}
