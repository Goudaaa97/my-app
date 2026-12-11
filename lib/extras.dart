import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'data.dart';
import 'store.dart';
import 'theme.dart';

// ---------- extras prefs (mirrors the Kotlin "rafiq_extras" file) ----------
class X {
  static SharedPreferences? _sp;
  static Future<SharedPreferences> get sp async =>
      _sp ??= await SharedPreferences.getInstance().timeout(const Duration(seconds: 8));
  static String? _get(String k) => _sp?.getString(k);
  static bool flag(String k, bool d) {
    final v = _get('x_$k');
    return v == null ? d : v == '1';
  }

  static Future<void> setFlag(String k, bool v) async => (await sp).setString('x_$k', v ? '1' : '0');
  static int intOf(String k, int d) {
    final v = _get('x_$k');
    return v == null ? d : (int.tryParse(v) ?? d);
  }

  static Future<void> setInt(String k, int v) async => (await sp).setString('x_$k', v.toString());
  static Future<void> setStr(String k, String v) async => (await sp).setString('x_$k', v);
  static String? str(String k) => _get('x_$k');
}

// ---------- daily reminder ----------
class Reminder {
  static final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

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
    await _p.initialize(const InitializationSettings(android: android));
    _ready = true;
  }

  static Future<void> schedule() async {
    await init();
    final on = X.flag('rem_on', false);
    await _p.cancel(7);
    if (!on) return;
    final h = X.intOf('rem_h', 18);
    final m = X.intOf('rem_m', 0);
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily2',
        'تنبيه التمرين اليومي',
        channelDescription: 'Daily workout reminder',
        importance: Importance.high,
        priority: Priority.high,
        enableVibration: true,
        playSound: true,
        fullScreenIntent: false,
      ),
    );
    Future<void> fire(AndroidScheduleMode mode) => _p.zonedSchedule(
          7,
          Lang.en ? 'Workout time' : 'وقت التمرين',
          Lang.en ? "Let's go champ, today's workout is waiting." : 'يلا يا بطل، تمرين النهارده مستنيك.',
          when,
          details,
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
    try {
      await fire(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (_) {
      try {
        await fire(AndroidScheduleMode.inexactAllowWhileIdle);
      } catch (_) {}
    }
  }

  static Future<bool> askPermission() async {
    await init();
    try {
      final android = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final asked = await android?.requestNotificationsPermission();
      // المصدر الحقيقي للحقيقة هو حالة الإشعارات نفسها: لو التطبيق مسموح له
      // بالإشعارات بالفعل، الطلب بيرجع false في بعض الأجهزة والمفتاح كان بيقفل بلا سبب.
      final enabled = await android?.areNotificationsEnabled();
      if (enabled != null) return enabled;
      return asked ?? true;
    } catch (_) {
      return false;
    }
  }

  /// عدد التنبيهات المجدولة فعلًا — للتأكد إن الجدولة نجحت مش بس إن المفتاح اتفتح.
  static Future<int> pending() async {
    await init();
    try {
      return (await _p.pendingNotificationRequests()).length;
    } catch (_) {
      return 0;
    }
  }
}

// ---------- cheer voice ----------
class CheerVoice {
  static final AudioPlayer _p = AudioPlayer();
  static final math.Random _r = math.Random();

  static Future<void> play(String file, String line) async {
    if (!X.flag('cheer_snd', true)) return;
    try {
      if (file.isNotEmpty) {
        await _p.stop();
        await _p.play(AssetSource('cheer/$file'));
        return;
      }
      final i = 1 + _r.nextInt(9);
      await _p.stop();
      await _p.play(AssetSource('cheer/${Lang.fem ? 'cheer_f' : 'cheer_'}$i.mp3'));
    } catch (_) {}
  }
}

// ---------- rest timer ----------
class RestTimer extends ChangeNotifier {
  static final RestTimer i = RestTimer._();
  RestTimer._();
  int left = 0;
  int total = 90;
  bool ringing = false;
  Timer? _t;
  AudioPlayer? _beepPlayer;
  AudioPlayer get _beep => _beepPlayer ??= AudioPlayer();

  void start([int? secs]) {
    total = secs ?? X.intOf('rest_s', 90);
    left = total;
    ringing = false;
    notifyListeners();
    _t?.cancel();
    _t = Timer.periodic(const Duration(milliseconds: 250), (_) {
      left--;
      if (left <= 0) {
        _t?.cancel();
        left = 0;
        ringing = true;
        notifyListeners();
        _ring();
        return;
      }
      notifyListeners();
    });
  }

  Future<void> _ring() async {
    for (var k = 0; k < 10; k++) {
      if (!ringing) break;
      if (X.flag('rest_vib', true)) HapticFeedback.heavyImpact();
      if (X.flag('rest_snd', true)) {
        try {
          await _beep.stop();
          await _beep.play(AssetSource('sfx/beep.wav'));
        } catch (_) {}
      }
      await Future<void>.delayed(const Duration(milliseconds: 1400));
    }
    ringing = false;
    notifyListeners();
  }

  void add(int s) {
    left = math.max(0, left + s);
    total = math.max(total, left);
    notifyListeners();
  }

  void stop() {
    _t?.cancel();
    left = 0;
    ringing = false;
    notifyListeners();
  }
}

class RestOverlay extends StatelessWidget {
  const RestOverlay({super.key});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return AnimatedBuilder(
      animation: RestTimer.i,
      builder: (_, __) {
        final r = RestTimer.i;
        if (!r.ringing && r.left <= 0) return const SizedBox.shrink();
        if (r.ringing) {
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(color: Red, borderRadius: BorderRadius.circular(50)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              TC('⏰ ${tr('الراحة خلصت')}', size: 18, w: FontWeight.w800, c: Colors.white),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: r.stop,
                child: Container(
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(50)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: TC(tr('إيقاف'), size: 15, w: FontWeight.w800, c: Red),
                ),
              ),
            ]),
          );
        }
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(50)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                value: r.total <= 0 ? 0 : (r.left / r.total).clamp(0.0, 1.0),
                strokeWidth: 3,
                color: Yel,
                backgroundColor: const Color(0x55FFFFFF),
              ),
            ),
            const SizedBox(width: 12),
            TC('⏱ ${tr('راحة')} ${(r.left ~/ 60)}:${(r.left % 60).toString().padLeft(2, '0')}', size: 18, w: FontWeight.w800, c: p.bg),
            const SizedBox(width: 10),
            GestureDetector(onTap: () => r.add(15), child: const T('+15', size: 15, w: FontWeight.bold, c: Yel)),
            const SizedBox(width: 10),
            GestureDetector(onTap: r.stop, child: T(tr('تخطّي'), size: 15, w: FontWeight.bold, c: p.bg)),
          ]),
        );
      },
    );
  }
}

// ---------- biometric lock ----------
class Bio {
  static final LocalAuthentication _a = LocalAuthentication();
  static Future<bool> available() async {
    try {
      return await _a.canCheckBiometrics || await _a.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<String?> prompt() async {
    try {
      final ok = await _a.authenticate(
        localizedReason: Lang.en ? 'Unlock with your fingerprint' : 'افتح ببصمتك',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      return ok ? null : (Lang.en ? 'Cancelled.' : 'اتلغى.');
    } catch (e) {
      return e.toString();
    }
  }
}

class LockScreen extends StatefulWidget {
  final Store st;
  const LockScreen(this.st, {super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String msg = '';

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 300), _go);
  }

  Future<void> _go() async {
    final r = await Bio.prompt();
    if (!mounted) return;
    if (r == null) {
      widget.st.locked = false;
      widget.st.notifyListeners();
    } else {
      setState(() => msg = r);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Rack,
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const TC('رفيق الحديد', size: 40, c: Colors.white),
        const SizedBox(height: 14),
        const Logo(size: 76),
        const SizedBox(height: 14),
        const T('التطبيق مقفول ببصمتك', size: 16, c: DimTxt, align: TextAlign.center),
        const SizedBox(height: 14),
        Btn('افتح بالبصمة', onClick: _go),
        const SizedBox(height: 10),
        Btn('خروج من الحساب', bg: const Color(0xFF24262B), fg: Colors.white, onClick: () async {
          widget.st.locked = false;
          await widget.st.signOut();
        }),
        if (msg.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: T(msg, size: 13, c: DimTxt, align: TextAlign.center),
          ),
      ]),
    );
  }
}

// ---------- settings panels for the Me tab ----------
class ExtrasPanels extends StatefulWidget {
  final Store st;
  const ExtrasPanels(this.st, {super.key});
  @override
  State<ExtrasPanels> createState() => _ExtrasPanelsState();
}

class _ExtrasPanelsState extends State<ExtrasPanels> {
  bool remOn = false;
  int h = 18, m = 0;
  String note = '';
  bool noteOk = false;
  int restS = 90;
  bool snd = true, vib = true, cheerSnd = true, bio = false;
  String bn = '';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await X.sp;
    setState(() {
      remOn = X.flag('rem_on', false);
      h = X.intOf('rem_h', 18);
      m = X.intOf('rem_m', 0);
      restS = X.intOf('rest_s', 90);
      snd = X.flag('rest_snd', true);
      vib = X.flag('rest_vib', true);
      cheerSnd = X.flag('cheer_snd', true);
      bio = X.flag('bio', false);
      _loaded = true;
    });
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: h, minute: m));
    if (t == null) return;
    setState(() {
      h = t.hour;
      m = t.minute;
    });
    await X.setInt('rem_h', h);
    await X.setInt('rem_m', m);
    await Reminder.schedule();
  }

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    if (!_loaded) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TC('تنبيه التمرين اليومي', size: 18, w: FontWeight.w800),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: T('إشعار كل يوم في الميعاد اللي تختاره.', size: 13, c: p.mute),
          ),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChipBtn('شغّال', on: remOn, onClick: () async {
              setState(() {
                note = Lang.en ? 'Turning the reminder on…' : 'بشفعّل التنبيه…';
                noteOk = true;
              });
              final ok = await Reminder.askPermission();
              if (!ok) {
                setState(() {
                  noteOk = false;
                  note = Lang.en
                      ? 'Notifications are blocked for the app. Allow them from phone settings, then try again.'
                      : 'الإشعارات مقفولة للتطبيق. فعّلها من إعدادات الموبايل وبعدين جرّب تاني.';
                });
                return;
              }
              await X.setFlag('rem_on', true);
              await Reminder.schedule();
              final n = await Reminder.pending();
              final hh = h.toString().padLeft(2, '0'), mm = m.toString().padLeft(2, '0');
              setState(() {
                remOn = true;
                noteOk = n > 0;
                note = n > 0
                    ? (Lang.en ? 'Reminder is on, every day at $hh:$mm.' : 'التنبيه اتفعّل، كل يوم الساعة $hh:$mm.')
                    : (Lang.en ? "The reminder did not get scheduled. Check the app's notification settings." : 'التنبيه ما اتظبطش. بص على إعدادات إشعارات التطبيق.');
              });
            }),
            ChipBtn('مقفول', on: !remOn, onClick: () async {
              await X.setFlag('rem_on', false);
              await Reminder.schedule();
              setState(() => remOn = false);
            }),
          ]),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _pickTime,
            child: Container(
              decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                T('الميعاد:', size: 15, c: p.mute),
                const SizedBox(width: 8),
                TC('${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}', size: 18, w: FontWeight.w800),
              ]),
            ),
          ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: T(note, size: 13, c: noteOk ? Grn : Red),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: T('التنبيه ممكن يتأخر دقايق حسب توفير البطارية.', size: 12, c: p.mute),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TC('تايمر الراحة', size: 18, w: FontWeight.w800),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: T('بيشتغل لوحده لما تعلّم مجموعة ✓، وبيرنّ ويهتز لما الراحة تخلص.', size: 13, c: p.mute),
          ),
          Wrap(spacing: 6, runSpacing: 6, children: [45, 60, 90, 120, 180].map((v) {
            return ChipBtn(v < 60 ? '$v ث' : '${v ~/ 60}:${(v % 60).toString().padLeft(2, '0')} د', on: restS == v, onClick: () async {
              await X.setInt('rest_s', v);
              setState(() => restS = v);
            });
          }).toList()),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChipBtn(snd ? 'الصوت: شغّال' : 'الصوت: مقفول', on: snd, onClick: () async {
              await X.setFlag('rest_snd', !snd);
              setState(() => snd = !snd);
            }),
            ChipBtn(vib ? 'الاهتزاز: شغّال' : 'الاهتزاز: مقفول', on: vib, onClick: () async {
              await X.setFlag('rest_vib', !vib);
              setState(() => vib = !vib);
            }),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          ChipBtn(cheerSnd ? 'صوت التشجيع: شغّال' : 'صوت التشجيع: مقفول', on: cheerSnd, onClick: () async {
            await X.setFlag('cheer_snd', !cheerSnd);
            setState(() => cheerSnd = !cheerSnd);
          }),
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TC('الدخول ببصمة الإصبع', size: 18, w: FontWeight.w800),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChipBtn('شغّال', on: bio, onClick: () async {
              if (!await Bio.available()) {
                setState(() => bn = Lang.en ? 'No fingerprint is set up on this phone.' : 'مفيش بصمة متسجّلة على الموبايل ده.');
                return;
              }
              final r = await Bio.prompt();
              if (r == null) {
                await X.setFlag('bio', true);
                setState(() {
                  bio = true;
                  bn = '';
                });
              } else {
                setState(() => bn = r);
              }
            }),
            ChipBtn('مقفول', on: !bio, onClick: () async {
              await X.setFlag('bio', false);
              setState(() => bio = false);
            }),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: T('التطبيق بيتقفل لما تسيبه أكتر من نص دقيقة.', size: 12, c: p.mute),
          ),
          if (bn.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: T(bn, size: 13, c: Red),
            ),
        ]),
      ),
    ]);
  }
}

/// Wires the store's cheer + vibrate hooks into sound and haptics.
void wireEffects(Store st) {
  st.onVibrate = (ms) {
    if (ms >= 100) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  };
  st.onCheer = (kind, text, big, voice) {
    // Same rule as the Kotlin v0.11 app: a ticked set only speaks sometimes,
    // a finished exercise or session always does.
    if (kind == 'set' && math.Random().nextDouble() > 0.35) return;
    CheerVoice.play(voice, text);
  };
  st.onRestStart = () => RestTimer.i.start();
}
