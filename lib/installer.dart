/// تثبيت الـAPK من جوه التطبيق (أندرويد).
///
/// التنزيل بيحصل في Dart، والكوتلن بتاع التطبيق بيفتح شاشة التثبيت الرسمية
/// على الملف اللي اتنزّل. أندرويد مش بيسمح بتثبيت من غير ضغطة، فالليلة
/// الوحيدة اللي المستخدم بيدوسها هي «تثبيت» في شاشة النظام.
library;

import 'dart:io';

import 'package:flutter/services.dart';

class ApkInstaller {
  static const MethodChannel _ch = MethodChannel('app.rafiq.elhadid/update');

  /// رقم البناء المثبت فعليًا، مقروء من نظام أندرويد (مش من ثابت في الكود).
  /// بيرجع null لو مش أندرويد أو لو القناة مش متاحة.
  static Future<int?> installedBuild() async {
    if (!Platform.isAndroid) return null;
    try {
      final v = await _ch.invokeMethod<num>('installedBuild');
      final n = v?.toInt() ?? -1;
      return n > 0 ? n : null;
    } catch (_) {
      return null;
    }
  }

  /// هل التطبيق مسموح له يفتح شاشة تثبيت تطبيقات؟ (أندرويد 8+)
  static Future<bool> canInstall() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _ch.invokeMethod<bool>('canInstall')) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// بيفتح شاشة التثبيت على الملف.
  /// النتيجة: installed (شاشة التثبيت اتفتحت) / permission (محتاج إذن) / error.
  static Future<String> install(String path) async {
    if (!Platform.isAndroid) return 'error';
    try {
      return (await _ch.invokeMethod<String>('install', {'path': path})) ?? 'error';
    } catch (_) {
      return 'error';
    }
  }

  /// شاشة إعدادات «تثبيت تطبيقات مش معروفة» بتاعة التطبيق ده.
  static Future<void> openInstallSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _ch.invokeMethod<void>('openInstallSettings');
    } catch (_) {
      // لو الإعدادات مش متاحة، شاشة التثبيت نفسها بتوديه هناك.
    }
  }
}
