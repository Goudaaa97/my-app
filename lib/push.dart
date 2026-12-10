import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';
import 'notify.dart';

/// إشعارات السيرفر (Firebase Cloud Messaging).
///
/// الملف ده هو الإضافة الوحيدة لخاصية البث من لوحة الأدمن. بياخد توكن الجهاز
/// من FCM ويسجّله في جدول device_tokens على Supabase عشان السيرفر يبعت له.
///
/// ملاحظتين مهمين اتعلموا بالطريقة الصعبة:
/// 1. طلب إذن الإشعارات لازم يكون بعد ما التطبيق يفتح أول شاشة (فيه Activity)،
///    مش من main() قبل runApp — قبل كده الطلب بيرمي استثناء من غير ما يظهر أي
///    مربع حوار، والتوكن ما بيتجيبش خالص.
/// 2. أي استثناء هنا بيتسجل في [lastError] بدل ما يتاكل في صمت، عشان نقدر نقول
///    للمستخدم جهازه مسجّل ولا لأ.

@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage m) async {}

class Push {
  static bool _ready = false;
  static String? _token;
  static StreamSubscription<String>? _refreshSub;
  static String? lastError;

  /// آخر حالة اتعرفت: null = لسه، true = اتسجل على السيرفر، false = لأ.
  static bool? registered;

  /// نص قصير يظهر في الإعدادات: هل الجهاز ده مسجّل للإشعارات ولا لأ.
  static String statusText(bool en) {
    if (_token == null) {
      return en ? 'This device is not registered for notifications yet.' : 'الجهاز ده لسه ما اتسجلش للإشعارات.';
    }
    if (registered == true) {
      return en ? 'This device is registered for notifications ✓' : 'الجهاز ده مسجّل للإشعارات ✓';
    }
    return en ? 'Device token ready, not saved to the server yet.' : 'توكن الجهاز جاهز، بس لسه ما اتحفظش على السيرفر.';
  }

  /// تهيئة Firebase والتوكن — من غير أي طلب إذن (ده بيحتاج شاشة مفتوحة).
  static Future<void> init() async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
      final m = FirebaseMessaging.instance;
      FirebaseMessaging.onMessage.listen((msg) {
        final n = msg.notification;
        if (n != null) Notify.showPush(n.title ?? 'رفيق الحديد', n.body ?? '');
      });
      _refreshSub = m.onTokenRefresh.listen((t) {
        _token = t;
        sync();
      });
      _token = await m.getToken();
      _ready = true;
      lastError = null;
    } catch (e) {
      lastError = 'init: $e';
      debugPrint('push init failed: $e');
    }
  }

  /// طلب إذن الإشعارات — لازم يتنادى بعد أول فريم (شاشة موجودة).
  static Future<bool> askPermission() async {
    await init();
    try {
      final s = await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      // لو المستخدم وافق، التوكن بيبقى متاح؛ لو رفض، بنسيب الحالة زي ما هي.
      if (_token == null) _token = await FirebaseMessaging.instance.getToken();
      if (s.authorizationStatus == AuthorizationStatus.denied) {
        lastError = 'permission: denied';
        return false;
      }
      sync();
      return true;
    } catch (e) {
      lastError = 'permission: $e';
      debugPrint('push permission failed: $e');
      return false;
    }
  }

  static void sync() {
    unawaited(_sync());
  }

  static Future<void> _sync() async {
    await init();
    var t = _token;
    if (t == null) {
      // التوكن ممكن يكون فشل وقت التهيئة (مثلاً قبل ما يكون فيه نت) — بنجرّب تاني هنا.
      try {
        t = await FirebaseMessaging.instance.getToken();
        _token = t;
      } catch (e) {
        lastError = 'token: $e';
      }
    }
    final uid = Api.uid;
    if (t == null || uid == null || Api.access == null) {
      registered = false;
      return;
    }
    try {
      await Api.upsert(
        'device_tokens',
        {
          'token': t,
          'user_id': uid,
          'platform': 'android',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        'token',
      );
      registered = true;
      lastError = null;
    } catch (e) {
      // من غير نت: هيتبعت تاني في أول فتحة بعد كده
      registered = false;
      lastError = 'save: $e';
    }
  }

  /// بيتنادى قبل تسجيل الخروج عشان الجهاز ما يفضلش بياخد إشعارات حساب اتقفل
  static Future<void> clear() async {
    final t = _token;
    if (t == null || Api.access == null) return;
    try {
      await Api.delete('device_tokens', 'token=eq.$t');
      registered = false;
    } catch (_) {}
  }
}
