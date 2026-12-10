import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'data.dart';
import 'extras.dart';
import 'store.dart';

/// ============================================================================
/// ريميندرز رفيق الحديد — 5 أنواع، نص دايناميكي، سقف 2 في اليوم، هدوء بالليل.
///
/// ده الملف الجديد الوحيد المطلوب. بيتبني على نفس المكتبات اللي في pubspec
/// (flutter_local_notifications ^18, timezone ^0.9, flutter_timezone ^3).
///
/// نقاط النداء المطلوبة:
///   main():            await Notify.init(); await Notify.sync(st);
///   AppLifecycle.resumed:  Notify.sync(widget.st);
///   بعد أي تغيير بيانات: Notify.sync(st);   // persist / saveWorkout / addFood / addWeight / chooseDay
///   بعد حفظ تمرين:      Notify.win(st);      // إشعار الإنجاز (مش تذكير)
/// ============================================================================

enum Rem { workout, food, weight, streak, win }

class Notify {
  static final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Timer? _deb;

  /// ids ثابتة عشان نقدر نلغي ونعيد الجدولة من غير تكرار
  static const Map<Rem, int> ids = {
    Rem.workout: 70,
    Rem.food: 71,
    Rem.weight: 72,
    Rem.streak: 73,
    Rem.win: 74,
  };

  static const Map<Rem, String> _key = {
    Rem.workout: 'wf',
    Rem.food: 'fd',
    Rem.weight: 'wt',
    Rem.streak: 'sk',
    Rem.win: 'wn',
  };

  /// 22:30 → 07:00 ممنوع أي إشعار
  static const int quietFrom = 22 * 60 + 30;
  static const int quietTo = 7 * 60;

  /// سقف الإشعارات في اليوم
  static const int dailyCap = 2;

  /// ترتيب الأولوية عند تطبيق السقف
  static const List<Rem> priority = [Rem.streak, Rem.workout, Rem.food, Rem.weight];

  // ---------------------------------------------------------------- init ----
  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _p.initialize(
      const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (r) => _onTap(r.payload),
    );
    _ready = true;
  }

  static Future<bool> askPermission() async {
    await init();
    try {
      final a = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final ok = await a?.requestNotificationsPermission();
      return ok ?? true;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------ settings ----
  static bool isOn(Rem t) => X.flag('nf_${_key[t]}_on', _defaultOn(t));
  static Future<void> setOn(Rem t, bool v) => X.setFlag('nf_${_key[t]}_on', v);
  static int hourOf(Rem t) => X.intOf('nf_${_key[t]}_h', _defaultH(t));
  static int minOf(Rem t) => X.intOf('nf_${_key[t]}_m', _defaultM(t));
  static Future<void> setTime(Rem t, int h, int m) async {
    await X.setInt('nf_${_key[t]}_h', h);
    await X.setInt('nf_${_key[t]}_m', m);
  }

  static bool _defaultOn(Rem t) => t != Rem.weight; // الوزن اختياري
  static int _defaultH(Rem t) => switch (t) {
        Rem.workout => 18,
        Rem.food => 21,
        Rem.weight => 8,
        Rem.streak => 22,
        Rem.win => 0,
      };
  static int _defaultM(Rem t) => switch (t) {
        Rem.workout => 30,
        Rem.food => 15,
        Rem.weight => 0,
        Rem.streak => 0,
        Rem.win => 0,
      };

  /// إيقاف مؤقت للنوع (بعد إقفالين متتاليين) — التاريخ بالمللي
  static int _pauseUntil(Rem t) => X.intOf('nf_${_key[t]}_pause', 0);
  static int _ignored(Rem t) => X.intOf('nf_${_key[t]}_ign', 0);
  static Future<void> _setIgnored(Rem t, int n) => X.setInt('nf_${_key[t]}_ign', n);
  static Future<void> _setPause(Rem t, int until) => X.setInt('nf_${_key[t]}_pause', until);

  // --------------------------------------------------------------- sync ----
  /// نداء سريع وآمن من أي مكان: بيجمّع النداءات في واحدة
  static void sync(Store st) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 800), () => _sync(st));
  }

  static Future<void> _sync(Store st) async {
    await init();
    await _settlePast(st);
    for (final id in ids.values) {
      await _p.cancel(id);
    }
    if (!isOn(Rem.workout) && !isOn(Rem.food) && !isOn(Rem.weight) && !isOn(Rem.streak)) {
      await X.setFlag('nf_plan', false);
      return;
    }

    final now = tz.TZDateTime.now(tz.local);
    final list = <_Slot>[];

    void add(Rem t, tz.TZDateTime at) {
      if (!at.isAfter(now)) return;
      if (!_awake(at)) return;
      list.add(_Slot(t, at));
    }

    // 1) الستريك في خطر — آخر فرصة قبل الهدوء
    if (isOn(Rem.streak) && _streakAtRisk(st)) {
      add(Rem.streak, _todayAt(now, hourOf(Rem.streak), minOf(Rem.streak)));
    }
    // 2) تمرينة النهاردة — طالما لسه ما خلصش
    if (isOn(Rem.workout) && !_workoutDone(st) && _hasPlanToday(st)) {
      add(Rem.workout, _todayAt(now, hourOf(Rem.workout), minOf(Rem.workout)));
    }
    // 3) تسجيل الأكل — أقل من وجبتين
    if (isOn(Rem.food) && _mealsToday(st) < 2) {
      add(Rem.food, _todayAt(now, hourOf(Rem.food), minOf(Rem.food)));
    }
    // 4) يوم الوزن — مفيش وزن في آخر 7 أيام (الجمعة الصبح)
    if (isOn(Rem.weight) && _weightStale(st)) {
      add(Rem.weight, _nextFriday(now, hourOf(Rem.weight), minOf(Rem.weight)));
    }

    // السقف: أول 2 حسب الأولوية
    list.sort((a, b) => priority.indexOf(a.t).compareTo(priority.indexOf(b.t)));
    final chosen = list.take(dailyCap).toList();
    for (final s in chosen) {
      final txt = _text(st, s.t);
      await _fire(s.t, tr(txt.$1), tr(txt.$2), s.at);
    }
    await X.setFlag('nf_plan', true);
  }

  // --------------------------------------------------------- scheduling ----
  static Future<void> _fire(Rem t, String title, String body, tz.TZDateTime at) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'rafiq_${_key[t]}',
        _chanName(t),
        channelDescription: 'رفيق الحديد — ${_chanName(t)}',
        importance: Importance.high,
        priority: Priority.high,
        enableVibration: true,
        playSound: true,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
    Future<void> go(AndroidScheduleMode mode) => _p.zonedSchedule(
          ids[t]!,
          title,
          body,
          at,
          details,
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          payload: _key[t],
        );
    try {
      await go(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (_) {
      try {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
      } catch (_) {}
    }
  }

  /// إشعار الإنجاز — بيتنادى بعد حفظ تمرين أو رقم جديد
  static Future<void> win(Store st, {String? exercise, String? weight}) async {
    await init();
    if (!isOn(Rem.win)) return;
    if (DateTime.now().millisecondsSinceEpoch < _pauseUntil(Rem.win)) return;
    final at = tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1));
    if (!_awake(at)) return;
    final v = DateTime.now().day % 3;
    final n = st.streakN;
    final title = switch (v) { 0 => 'تمرينة خلصت', 1 => 'رقم جديد', _ => 'الستريك بقى $n' };
    final body = switch (v) {
      0 => '${_kg(st)} كيلو شلتهم النهاردة. عاش.',
      1 => '${exercise ?? 'تمرينك'} بقى ${weight ?? ''} كيلو. كمّل كده.',
      _ => 'يوم ورا يوم. أنت ماشي صح.',
    };
    await _fire(Rem.win, tr(title), tr(body), at);
  }

  /// إشعار جاي من السيرفر (بث الأدمن) — بيتعرض بنفس ستايل إشعارات التطبيق
  static Future<void> showPush(String title, String body) async {
    await init();
    const details = AndroidNotificationDetails(
      'rafiq_push',
      'رسايل رفيق الحديد',
      channelDescription: 'رسايل بتيجي من إدارة التطبيق',
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(''),
    );
    try {
      await _p.show(9001, title, body, const NotificationDetails(android: details));
    } catch (_) {}
  }

  static Future<void> _onTap(String? payload) async {
    // المستخدم دُس على الإشعار = اتعامل معاه
    if (payload == null) return;
    for (final t in Rem.values) {
      if (_key[t] == payload) await _setIgnored(t, 0);
    }
  }

  /// مقارنة الخطة اللي فاتت بالواقع: اتحقق الشرط = acted، لسه = ignored
  static Future<void> _settlePast(Store st) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final t in priority) {
      final at = X.intOf('nf_${_key[t]}_at', 0);
      if (at == 0 || at > now) continue;
      final met = switch (t) {
        Rem.workout => _workoutDone(st),
        Rem.food => _mealsToday(st) >= 2,
        Rem.weight => !_weightStale(st),
        Rem.streak => !_streakAtRisk(st),
        Rem.win => true,
      };
      if (met) {
        await _setIgnored(t, 0);
      } else {
        final n = _ignored(t) + 1;
        await _setIgnored(t, n);
        if (n >= 2) {
          await _setPause(t, now + const Duration(days: 3).inMilliseconds);
          await _setIgnored(t, 0);
        }
      }
      await X.setInt('nf_${_key[t]}_at', 0);
    }
  }

  // --------------------------------------------------------- conditions ----
  static bool _workoutDone(Store st) {
    final d = todayKey();
    return st.ses.any((s) {
      final at = (s['at'] as num?)?.toInt() ?? 0;
      if (at <= 0) return false;
      final dt = DateTime.fromMillisecondsSinceEpoch(at);
      return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}' == d;
    });
  }

  static bool _started(Store st) => ((st.cur?['ex'] as List?) ?? const []).whereType<Map>().any(
      (e) => ((e['sets'] as List?) ?? const []).whereType<Map>().any((s) => '${s['w'] ?? ''}'.isNotEmpty || '${s['r'] ?? ''}'.isNotEmpty));

  static bool _hasPlanToday(Store st) => ((st.cur?['ex'] as List?) ?? const []).isNotEmpty;

  static int _mealsToday(Store st) => (st.food[todayKey()] ?? const []).length;

  static bool _weightStale(Store st) {
    final w = ((st.P['weights'] as List?) ?? const []).whereType<Map>().toList();
    if (w.isEmpty) return true;
    final last = w.map((e) => (e['d'] ?? '').toString()).where((d) => d.isNotEmpty).toList()..sort();
    if (last.isEmpty) return true;
    return !last.contains(todayKey()) && last.last.compareTo(todayKey(-6)) < 0;
  }

  static bool _streakAtRisk(Store st) {
    final n = st.streakN;
    if (n < 2) return false;
    // لو النهاردة فيه أي تسجيل، الستريك مش في خطر
    if (_mealsToday(st) > 0) return false;
    if (_workoutDone(st)) return false;
    final w = ((st.P['weights'] as List?) ?? const []).whereType<Map>();
    if (w.any((e) => (e['d'] ?? '') == todayKey())) return false;
    return true;
  }

  // ------------------------------------------------------------- strings ---
  /// (عنوان، نص) — الأرقام بتتحسب هنا لحظة الجدولة
  static (String, String) _text(Store st, Rem t) {
    final v = DateTime.now().day % 3; // تنويع يومي بدون تخزين
    switch (t) {
      case Rem.workout:
        final exs = ((st.cur?['ex'] as List?) ?? const []).whereType<Map>().toList();
        if (_started(st)) {
          return ('لسه فاضل تمرينة النهاردة', 'كمّل من حيث ما وقفت. أرقامك محفوظة.');
        }
        if (exs.isEmpty) {
          return ('تمرينة النهاردة', 'افتح التطبيق وشوف تمرينة النهاردة.');
        }
        final name = (st.cur?['name'] ?? '').toString();
        final mins = (exs.length * 9 + num_((st.cur?['cardio'] ?? const {})['min']) + 10).round();
        final head = name.isEmpty
            ? '${_ar(exs.length)} تمارين · حوالي ${_ar(mins)} دقيقة.'
            : '$name · ${_ar(exs.length)} تمارين · حوالي ${_ar(mins)} دقيقة.';
        return switch (v) {
          0 => ('تمرينة النهاردة مستنياك', '$head ابدأ من هنا.'),
          1 => ('لسه فاضل تمرينة النهاردة', '$head لو يومك زحمة، ابدأ بالتمرين الأول بس.'),
          _ => ('البار مستنيك', '$head سجّل أول مجموعة وهتلاقي نفسك كمّلت.'),
        };
      case Rem.food:
        final n = _mealsToday(st);
        return switch (v) {
          0 => ('فاضل تسجيل أكلك', 'سجّل اللي أكلته النهاردة، حتى لو أكلت برّه البيت.'),
          1 => ('يومك مقفول؟', 'دقيقة واحدة وتسجّل أكل النهاردة وتقفل يومك صح.'),
          _ => (_ar(n) == '0' ? 'لسه ما سجّلتش أكل' : '${_ar(n)} وجبة مسجّلة النهاردة', 'كمّل الباقي عشان السعرات تطلع مظبوطة.'),
        };
      case Rem.weight:
        return switch (v) {
          0 => ('يوم الوزن', 'اطلع على الميزان على الريق وسجّل الرقم.'),
          1 => ('وزنك من أسبوع', 'سجّل وزن النهاردة عشان نشوف الفرق.'),
          _ => ('30 ثانية على الميزان', 'الرقم ده اللي بنحسب عليه كل حاجة.'),
        };
      case Rem.streak:
        final n = st.streakN;
        return switch (v) {
          0 => ('ستريكك في خطر', '${_ar(n)} يوم ورا بعض. سجّل أكلة أو وزن وخلّيه يكمل.'),
          1 => ('فاضل شوية والستريك يقطع', 'أي حاجة تسجّلها النهاردة بتتحسب.'),
          _ => ('النهاردة لسه ما اتحسبتش', '${_ar(n)} يوم مش هضيّعهم. سجّل أي حاجة.'),
        };
      case Rem.win:
        return ('تمرينة خلصت', 'كمّل كده.');
    }
  }

  static String _kg(Store st) {
    var total = 0.0;
    for (final e in ((st.cur?['ex'] as List?) ?? const []).whereType<Map>()) {
      for (final s in ((e['sets'] as List?) ?? const []).whereType<Map>()) {
        if ((s['d'] as num?)?.toInt() == 1) total += num_(s['w']) * num_(s['r']);
      }
    }
    return total <= 0 ? 'شغل جامد' : total.round().toString();
  }

  /// أرقام عربية-هندية زي باقي التطبيق
  static String _ar(num n) {
    const m = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.round().toString().split('').map((c) => int.tryParse(c) != null ? m[int.parse(c)] : c).join();
  }

  static String _chanName(Rem t) => switch (t) {
        Rem.workout => 'تمرينة النهاردة',
        Rem.food => 'تسجيل الأكل',
        Rem.weight => 'يوم الوزن',
        Rem.streak => 'الستريك',
        Rem.win => 'إنجازات',
      };

  // ---------------------------------------------------------------- time ---
  static tz.TZDateTime _todayAt(tz.TZDateTime now, int h, int m) =>
      tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);

  static tz.TZDateTime _nextFriday(tz.TZDateTime now, int h, int m) {
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    while (d.weekday != DateTime.friday || !d.isAfter(now)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  static bool _awake(tz.TZDateTime at) {
    final mins = at.hour * 60 + at.minute;
    if (quietTo <= quietFrom) return mins >= quietTo && mins < quietFrom;
    return true;
  }
}

class _Slot {
  final Rem t;
  final tz.TZDateTime at;
  _Slot(this.t, this.at);
}
