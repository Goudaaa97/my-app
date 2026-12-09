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
/// مفيش أي تغيير في شكل التطبيق أو أي شاشة تانية.

@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage m) async {}

class Push {
  static bool _ready = false;
  static String? _token;
  static StreamSubscription<String>? _refreshSub;

  static Future<void> init() async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
      final m = FirebaseMessaging.instance;
      await m.requestPermission(alert: true, badge: true, sound: true);
      FirebaseMessaging.onMessage.listen((msg) {
        final n = msg.notification;
        if (n != null) Notify.showPush(n.title ?? 'رفيق الحديد', n.body ?? '');
      });
      _token = await m.getToken();
      _refreshSub = m.onTokenRefresh.listen((t) {
        _token = t;
        sync();
      });
      _ready = true;
    } catch (e) {
      debugPrint('push init failed: $e');
    }
  }

  static void sync() {
    unawaited(_sync());
  }

  static Future<void> _sync() async {
    final t = _token;
    final uid = Api.uid;
    if (t == null || uid == null || Api.access == null) return;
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
    } catch (_) {
      // من غير نت: هيتبعت تاني في أول فتحة بعد كده
    }
  }

  /// بيتنادى قبل تسجيل الخروج عشان الجهاز ما يفضلش بياخد إشعارات حساب اتقفل
  static Future<void> clear() async {
    final t = _token;
    if (t == null || Api.access == null) return;
    try {
      await Api.delete('device_tokens', 'token=eq.$t');
    } catch (_) {}
  }
}
